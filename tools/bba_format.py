"""BBA archive format of The Settlers 7 (History Edition): directory crypto and entry table.

Python port of parts of S7Packer by Eisenmonoxid (MIT license, see THIRD_PARTY_NOTICES.md),
which is itself a rewrite of SettlersArchiver by kitune.
Standard library only.
"""
import struct
import zlib

M = 0xFFFFFFFF
PROD_HEAD_DELTA, PROD_HEAD_LOOP = 1231853475, 7
PROD_FILE_DELTA, PROD_FILE_LOOP = 1532281822, 8
DIR_HEADER_KEYS = [623092400, 3578011951, 428883204, 211416760]
DIR_KEYS = [892421091, 3702197895, 3064602941, 189782668]
PROD_XOR = [68040748, 166934560, 1719695735, 4247314248]
ONE_MIB = 1048576
T_TEA, T_GZ, T_DIR = 2, 17, 256


def feistel(y, z, s, k):
    return ((((y >> 5) ^ (z << 2) & M) + (((y << 4) & M) ^ (z >> 3))) & M) ^ (((s ^ z) + (k ^ y)) & M)


def xxtea_decrypt(data, keys, delta, loops):
    n = len(data) // 4
    v = list(struct.unpack(f"<{n}I", data[:n * 4]))
    s = (loops * delta) & M
    while s != 0:
        e = (s >> 2) & 3
        z = v[0]
        for p in range(n - 1, 0, -1):
            y = v[p - 1]
            v[p] = (v[p] - feistel(y, z, s, keys[(p & 3) ^ e])) & M
            z = v[p]
        y0 = v[n - 1]
        v[0] = (v[0] - feistel(y0, z, s, keys[e])) & M
        s = (s - delta) & M
    return struct.pack(f"<{n}I", *v)


def xxtea_encrypt(data, keys, delta, loops):
    n = len(data) // 4
    v = list(struct.unpack(f"<{n}I", data))
    s, end = 0, (loops * delta) & M
    while s != end:
        s = (s + delta) & M
        e = (s >> 2) & 3
        y = v[n - 1]
        for p in range(n - 1):
            z = v[p + 1]
            v[p] = (v[p] + feistel(y, z, s, keys[(p & 3) ^ e])) & M
            y = v[p]
        z0 = v[0]
        v[n - 1] = (v[n - 1] + feistel(y, z0, s, keys[((n - 1) & 3) ^ e])) & M
    return struct.pack(f"<{n}I", *v)


def decrypt_gz_chunk(buf, off, name_len):
    v = list(struct.unpack_from("<4I", buf, off))
    for i in range(3, -1, -1):
        v[i] ^= v[(i + 3) & 3] ^ name_len ^ PROD_XOR[i]
    struct.pack_into("<4I", buf, off, *v)


def encrypt_gz_chunk(buf, off, name_len):
    v = list(struct.unpack_from("<4I", buf, off))
    for i in range(4):
        v[i] ^= v[(i + 3) & 3] ^ name_len ^ PROD_XOR[i]
    struct.pack_into("<4I", buf, off, *v)


def gunzip_all(data):
    out, rest = [], data
    while rest:
        d = zlib.decompressobj(31)
        out.append(d.decompress(rest))
        rest = d.unused_data
        if not d.eof:
            break
    return b"".join(out)


def read_directory(f):
    """Decrypted directory block of an open archive."""
    f.seek(0)
    magic, _ver, _res, hsize, _eid = struct.unpack("<3sBIII", f.read(16))
    if magic != b"BAF":
        raise ValueError("not a BBA archive")
    dh = xxtea_decrypt(f.read(hsize), DIR_HEADER_KEYS, PROD_HEAD_DELTA, PROD_HEAD_LOOP)
    off_low, off_high, length = struct.unpack_from("<III", dh)
    f.seek(off_low | (off_high << 32))
    return xxtea_decrypt(f.read(length), DIR_KEYS, PROD_FILE_DELTA, PROD_FILE_LOOP)


def read_entries(f):
    d = read_directory(f)
    _hs, off_entries, _off_hash = struct.unpack_from("<III", d)
    n_files = struct.unpack_from("<I", d, 272)[0]
    pos = off_entries + 4
    entries = []
    for _ in range(n_files):
        (ts, dsize, dcrc, ftype, _p, foff, _p1, csize, ccrc, bsize, _p2,
         nlen, noff, ndir, nfile) = struct.unpack_from("<QIIIIIIIIIIIIII", d, pos)
        name = d[pos + 64: pos + 64 + nlen].decode("ascii").rstrip("\0")
        entries.append(dict(name=name, type=ftype, off=foff, csize=csize, dsize=dsize, nlen=nlen, ts=ts,
                            dcrc=dcrc, ccrc=ccrc, bsize=bsize, noff=noff, ndir=ndir, nfile=nfile))
        pad = (nlen + 3) & ~3
        if nlen % 4 == 0:
            pad += 4
        pos += 64 + pad
    return entries


def read_hash_table(f):
    """(crc, offset) slots of the name hash table, in stored order."""
    d = read_directory(f)
    off_hash = struct.unpack_from("<I", d, 8)[0]
    n = struct.unpack_from("<I", d, off_hash)[0]
    return [struct.unpack_from("<II", d, off_hash + 4 + 8 * i) for i in range(n)]


def read_file(f, e):
    """Decompressed content of one gzip entry."""
    f.seek(e["off"])
    buf = bytearray(f.read(e["csize"]))
    for o in range(0, len(buf), ONE_MIB):
        if len(buf) - o >= 16:
            decrypt_gz_chunk(buf, o, e["nlen"])
    return gunzip_all(bytes(buf))
