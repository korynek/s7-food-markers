# Third-party notices

## S7Packer

`tools/bba_format.py`, `tools/bba_unpack.py` and `tools/bba_patch.py` are a Python port of the archive
code of **S7Packer** by **Eisenmonoxid**: https://github.com/Eisenmonoxid/S7Packer

S7Packer is a full rewrite of **SettlersArchiver**, the original tool by **kitune**
(https://wikiwiki.jp/settlers7/SettlersArchiver%E3%81%AE%E4%BD%BF%E3%81%84%E6%96%B9).
No code of SettlersArchiver is included here; the credit is for the original work on the format.

The port also differs from S7Packer in two details that were needed to reproduce the original
archives byte for byte (8-byte alignment of stored files, checksum over the 4-byte padded data).

S7Packer license (copied from its `LICENSE.txt`):

```
MIT License

Copyright (c) 2026 Eisenmonoxid

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## The Settlers 7

The Settlers 7 - Paths to a Kingdom and its History Edition are made by Blue Byte and published by
Ubisoft. No game files are part of this repository. The scripts change only the copy of the game
on the user's own computer.
