"""Self-test of the BBA tools on one of YOUR archives (read-only; writes only to a temp folder).

Usage: python -I test_tools.py <archive.bba>
1) bba_patch with no override must reproduce the archive byte for byte
2) bba_patch with one override must store exactly the new content, all other files unchanged
"""
import hashlib
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bba_format import read_entries, read_file, T_GZ
from bba_patch import patch


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def main():
    src = sys.argv[1]
    with tempfile.TemporaryDirectory() as t:
        same = os.path.join(t, "same.bba")
        patch(src, same, {})
        assert sha(same) == sha(src), "patch without override is not byte-identical"

        with open(src, "rb") as f:
            entries = [e for e in read_entries(f) if e["type"] == T_GZ]
            target = min(entries, key=lambda e: e["dsize"])
            before = {e["name"]: read_file(f, e) for e in entries}
        new = os.path.join(t, "new.txt")
        with open(new, "wb") as w:
            w.write(b"-- test content\r\n")
        out = os.path.join(t, "out.bba")
        patch(src, out, {target["name"]: new})
        with open(out, "rb") as f:
            after = {e["name"]: read_file(f, e) for e in read_entries(f) if e["type"] == T_GZ}
        assert after[target["name"]] == b"-- test content\r\n", "override content differs"
        assert all(after[n] == before[n] for n in before if n != target["name"]), "other files changed"
    print("OK: identical copy, override stored correctly, other files unchanged")


if __name__ == "__main__":
    main()
