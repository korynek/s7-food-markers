r"""Patch the main menu script of YOUR OWN copy of the game so the two intro videos are skipped.

Usage: python -I intro_patch.py <mainMenu.lua from your Interface.bba> <out.lua>

Input:  Script\local\menu\panel\menu\sectionMenus\mainMenu.lua extracted from the original Interface.bba
        of The Settlers 7 History Edition 1.12.1395 (checked by SHA256, anything else is refused).
Change: on the first start the menu no longer plays the Ubisoft and Blue Byte videos; it keeps the
        profile sync call the game makes after the first video and opens the main menu directly.
        The menu fly-in with the logo stays (it also runs the missing-profile check).
This file does not contain the game's script, only the byte position, a hash of the replaced
bytes and the 34 replacement bytes.
"""
import hashlib
import sys

ORIGINAL_SHA256 = "5C209609FEC874DDDC839F7C5007E265C81FA1E9B7B62BA71A7B87BBF079D27F"
OFFSET, OLD_LEN = 25256, 39
OLD_SHA256 = "2ABA58FD8F37A12D69EF24568A61043AF3A040A234DDE88E1AB7AA7B3A8CCB39"
NEW = b"e[n(163)][n(266)]()end\nl[n(230)]()"
RESULT_SHA256 = "E2677D8B89D6C5BEFAC54F3B4A8434398A66B2D4C9B438AF3068E9EADB9F2714"


def sha(b):
    return hashlib.sha256(b).hexdigest().upper()


def main():
    src, dst = sys.argv[1], sys.argv[2]
    data = open(src, "rb").read()
    if sha(data) != ORIGINAL_SHA256:
        sys.exit("mainMenu.lua is not the original of version 1.12.1395, nothing written")
    if sha(data[OFFSET:OFFSET + OLD_LEN]) != OLD_SHA256:
        sys.exit("unexpected content at the patch position, nothing written")
    out = data[:OFFSET] + NEW + data[OFFSET + OLD_LEN:]
    if sha(out) != RESULT_SHA256:
        sys.exit("patched file has an unexpected hash, nothing written")
    with open(dst, "wb") as w:
        w.write(out)
    print("intro patch written:", dst)


if __name__ == "__main__":
    main()
