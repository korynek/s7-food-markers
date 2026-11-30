r"""Write a copy of a Settlers 7 BBA archive with some files replaced.

Usage: python -I bba_patch.py <original.bba> <out.bba> --override "Arch\Name=local_file" [--override ...]

Every file that is not overridden is copied byte for byte from the original, including the
8-byte alignment padding and checksums, so with no --override the output equals the input.
Overridden files are gzip-compressed (level 9, same gzip header as the original archives).
Entry order, timestamps and the name hash table are kept.
Based on S7Packer by Eisenmonoxid (MIT), see THIRD_PARTY_NOTICES.md.
"""
import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bba_format import (M, read_entries, read_hash_table, xxtea_encrypt, encrypt_gz_chunk, PROD_HEAD_DELTA,
                        PROD_HEAD_LOOP, PROD_FILE_DELTA, PROD_FILE_LOOP, DIR_HEADER_KEYS, DIR_KEYS, ONE_MIB,
                        T_GZ, T_DIR)

HEAD_CRYPTID = 0x6D1A8389
DIRECTORY_CRYPTID = -0x1DDA2D688280896A
FILE_CRYPTID = 0x7D7F7696B57D7B42


def gzip_bytes(raw):
    # same header as the original archives: no mtime, XFL=2 (max), OS=11 (NTFS)
    c = zlib.compressobj(9, zlib.DEFLATED, -15, 9)
    body = c.compress(raw) + c.flush()
    return (b"\x1f\x8b\x08\x00\x00\x00\x00\x00\x02\x0b" + body +
            struct.pack("<II", zlib.crc32(raw) & M, len(raw) & M))


def padded(nlen):
    p = (nlen + 3) & ~3
    return p + 4 if nlen % 4 == 0 else p


def hash_size(n):
    c, pot = n + 1, 0
    while True:
        c >>= 1
        pot += 1
        if c == 0:
            break
    size = 1 << pot
    return size * 4 if n * 1.5 > size else size * 2


def patch(ref, dst, overrides):
    with open(ref, "rb") as f:
        ref_entries = read_entries(f)
        ref_table = read_hash_table(f)
    names = {e["name"]: e for e in ref_entries}
    for name in overrides:
        if name not in names or names[name]["type"] != T_GZ:
            raise ValueError("override target is not a file in the archive: " + name)

    entries, data = [], bytearray()
    with open(ref, "rb") as f:
        for r in ref_entries:
            name = r["name"]
            e = dict(name=name, nlen=r["nlen"], noff=r["noff"], ts=r["ts"], ndir=M, nfile=M)
            if r["type"] == T_DIR:
                e.update(type=T_DIR, dsize=0, dcrc=0, csize=0, ccrc=0, bsize=0, off=0)
            elif name in overrides:
                raw = open(overrides[name], "rb").read()
                gz = bytearray(gzip_bytes(raw))
                for o in range(0, len(gz), ONE_MIB):
                    if len(gz) - o >= 16:
                        encrypt_gz_chunk(gz, o, r["nlen"])
                pad = bytes((-len(gz)) % 8)
                # original archives: CompressedCRC32 covers the stored data padded to a multiple of 4
                ccrc = zlib.crc32(bytes(gz) + pad[:(-len(gz)) % 4]) & M
                e.update(type=T_GZ, dsize=len(raw), dcrc=zlib.crc32(raw) & M, csize=len(gz), ccrc=ccrc,
                         bsize=ONE_MIB, off=16 + 64 + len(data))
                data += gz + pad
            else:  # unchanged: stored bytes and original padding verbatim
                f.seek(r["off"])
                gz = f.read(r["csize"])
                pad = f.read((-r["csize"]) % 8)
                e.update(type=r["type"], dsize=r["dsize"], dcrc=r["dcrc"], csize=r["csize"], ccrc=r["ccrc"],
                         bsize=r["bsize"], off=16 + 64 + len(data))
                data += gz + pad
            entries.append(e)

    # file dictionary offsets and sibling links
    pos, offs, idx, children = 0, {}, {}, {}
    for i, e in enumerate(entries):
        offs[e["name"]], idx[e["name"]] = pos, i
        if e["name"] != ".":
            parent = e["name"].rsplit("\\", 1)[0] if "\\" in e["name"] else "."
            children.setdefault(parent, []).append(i)
        pos += 64 + padded(e["nlen"])
    for parent, kids in children.items():
        if parent not in idx or entries[idx[parent]]["type"] != T_DIR:
            raise ValueError("missing parent dir: " + parent)
        for i in range(len(kids) - 1):
            entries[kids[i]]["nfile"] = offs[entries[kids[i + 1]]["name"]]
        entries[idx[parent]]["ndir"] = offs[entries[kids[0]]["name"]]
    fdict = bytearray()
    for e in entries:
        rec = bytearray(64 + padded(e["nlen"]))
        struct.pack_into("<QIIIIIIIIIIIIII", rec, 0, e["ts"], e["dsize"], e["dcrc"], e["type"], 0, e["off"], 0,
                         e["csize"], e["ccrc"], e["bsize"], 0, e["nlen"], e["noff"], e["ndir"], e["nfile"])
        rec[64:64 + e["nlen"]] = e["name"].encode("ascii")
        fdict += rec

    # hash table: crc32(name) & mask, linear probing; keep the original slot layout when it holds the same set
    hs = hash_size(len(entries))
    table, used = [(0, 0)] * hs, [False] * hs
    for e in entries:
        h = zlib.crc32(e["name"].encode("ascii")) & M
        i = h & (hs - 1)
        while used[i]:
            i = (i + 1) & (hs - 1)
        table[i], used[i] = (h, offs[e["name"]]), True
    if len(ref_table) == hs and set(t for t in ref_table if t != (0, 0)) == set(t for t, u in zip(table, used) if u):
        table = ref_table

    d = bytearray(276)
    struct.pack_into("<III", d, 0, 64, 272, len(fdict) + 276)
    d[64:67] = b"BAF"
    struct.pack_into("<BIII", d, 67, 6, 7, 64, HEAD_CRYPTID)
    struct.pack_into("<q", d, 96, DIRECTORY_CRYPTID)
    struct.pack_into("<q", d, 148, FILE_CRYPTID)
    struct.pack_into("<I", d, 272, len(entries))
    directory = bytes(d) + bytes(fdict) + struct.pack("<I", hs) + b"".join(struct.pack("<II", *t) for t in table)
    directory = xxtea_encrypt(directory, DIR_KEYS, PROD_FILE_DELTA, PROD_FILE_LOOP)

    dh = bytearray(64)
    struct.pack_into("<IIIIq", dh, 0, (16 + 64 + len(data)) & M, (16 + 64 + len(data)) >> 32,
                     len(directory), zlib.crc32(directory) & M, DIRECTORY_CRYPTID)
    dh = xxtea_encrypt(bytes(dh), DIR_HEADER_KEYS, PROD_HEAD_DELTA, PROD_HEAD_LOOP)
    header = b"BAF" + struct.pack("<BIII", 6, 7, 64, HEAD_CRYPTID)
    with open(dst, "wb") as w:
        w.write(header + dh)
        w.write(data)
        w.write(directory)
    return len(entries)


def main():
    a = sys.argv[1:]
    overrides = {}
    for i, x in enumerate(a):
        if x == "--override":
            name, path = a[i + 1].split("=", 1)
            overrides[name] = path
    n = patch(a[0], a[1], overrides)
    print(f"wrote {a[1]}: {n} entries, {len(overrides)} replaced")


if __name__ == "__main__":
    main()
