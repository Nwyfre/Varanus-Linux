#!/usr/bin/python3
# SPDX-License-Identifier: MIT
"""Compare the uaccess device coverage of two directories of udev rules.

usage: python3 -I compare.py <dirA> <dirB>   (run by compare.sh)
Only lines with TAG+="uaccess" count. A vendor without a product counts as the whole
vendor. Rules that match on something else (device name, uinput) are listed as-is.
"""
import pathlib
import re
import sys

VEND = re.compile(r'ATTRS?\{(?:idVendor|id/vendor)\}=="([0-9a-fA-F]{4})"')
PROD = re.compile(r'ATTRS?\{(?:idProduct|id/product)\}=="([0-9a-fA-F|]+)"')
KERN = re.compile(r'KERNELS=="[^"]*?([0-9a-fA-F]{4}):([0-9a-fA-F]{3}\[[0-9a-fA-F]+\]|[0-9a-fA-F]{4}|\*)')


def load(d):
    exact, wild, other = set(), set(), []
    for f in sorted(pathlib.Path(d).glob("*.rules")):
        for line in f.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if 'TAG+="uaccess"' not in line:
                other.append((f.name, line))
                continue
            v = VEND.search(line)
            p = PROD.search(line)
            k = KERN.search(line)
            if v:
                vid = v.group(1).lower()
                prods = p.group(1).lower().split("|") if p else None
            elif k:
                vid = k.group(1).lower()
                g = k.group(2).lower()
                m = re.fullmatch(r"(\w{3})\[(\w+)\]", g)
                prods = None if g == "*" else [m.group(1) + c for c in m.group(2)] if m else [g]
            else:
                other.append((f.name, line))
                continue
            if prods is None:
                wild.add(vid)
            else:
                exact.update((vid, x) for x in prods)
    return exact, wild, other


def covered(pair, exact, wild):
    return pair in exact or pair[0] in wild


a, b = (load(x) for x in sys.argv[1:3])
for name, (x, y) in ((sys.argv[1], (a, b)), (sys.argv[2], (b, a))):
    only = sorted(p for p in x[0] if not covered(p, y[0], y[1]))
    wonly = sorted(v for v in x[1] if v not in y[1])
    print(f"== {name}: {len(x[0])} exact pairs, wildcard vendors {sorted(x[1])}")
    print(f"   wildcard vendors only in {name}: {wonly}")
    print(f"   pairs only in {name}: {len(only)}")
    byv = {}
    for v, p in only:
        byv.setdefault(v, []).append(p)
    for v, ps in sorted(byv.items()):
        print(f"     {v}: {' '.join(ps)}")
    print(f"   non-uaccess / unparsed rules in {name}: {len(x[2])}")
    for fn, line in x[2]:
        print(f"     {fn}: {line[:150]}")
