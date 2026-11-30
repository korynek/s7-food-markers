"""Extract files from a Settlers 7 BBA archive (read-only).

Usage: python -I bba_unpack.py <archive.bba> <output_dir> [--only <substring>]
       python -I bba_unpack.py <archive.bba> --list
Only gzip entries (scripts, data) are extracted; audio and video entries are skipped.
Based on S7Packer by Eisenmonoxid (MIT), see THIRD_PARTY_NOTICES.md.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bba_format import read_entries, read_file, T_DIR, T_GZ


def main():
    a = sys.argv[1:]
    src = a[0]
    with open(src, "rb") as f:
        files = [e for e in read_entries(f) if e["type"] != T_DIR and e["name"] != "."]
        if "--list" in a:
            for e in files:
                print(f'{e["type"]:4} {e["dsize"]:>10} {e["name"]}')
            print(f"# {len(files)} files")
            return
        out = a[1]
        only = a[a.index("--only") + 1].lower() if "--only" in a else None
        done = 0
        for e in files:
            if e["type"] != T_GZ or (only and only not in e["name"].lower()):
                continue
            dst = os.path.join(out, *e["name"].split("\\"))
            if not os.path.realpath(dst).startswith(os.path.realpath(out) + os.sep):
                raise ValueError("path escapes output dir: " + e["name"])
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, "wb") as w:
                w.write(read_file(f, e))
            done += 1
        print(f"extracted {done} files to {out}")


if __name__ == "__main__":
    main()
