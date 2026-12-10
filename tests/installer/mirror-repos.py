#!/usr/bin/python3 -I
# SPDX-License-Identifier: MIT
# Copies the Varanus OBS repos (x86_64_v3) to build-out/vm/varanus-mirror/<Project>/ for
# tests/installer/agama-vm-test.sh MIRROR=1. Metadata is copied byte for byte (signed
# repomd.xml, .asc, .key), so zypp's GPG check works as against OBS. Binary RPMs only (no
# src, devel or debuginfo); the metadata still lists those, which matters only if one is
# installed. OBS home projects are served from one host at about 40 KB/s per connection
# (docs/research/installer.md), so large files are fetched in parallel byte ranges and
# checked against the checksum in primary.xml (sha512 on OBS).
# Usage: tests/installer/mirror-repos.py [Project ...]   (default: Core Gaming Kernel)
import concurrent.futures as cf
import gzip
import hashlib
import os
import re
import sys
import urllib.request

BASE = "https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/{}/x86_64_v3/"
OUT = "build-out/vm/varanus-mirror"
PARTS = 16
CHUNK_MIN = 4 << 20


def get(url, rng=None):
    req = urllib.request.Request(url, headers={"Range": f"bytes={rng[0]}-{rng[1]}"} if rng else {})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def final_url(url):
    req = urllib.request.Request(url, method="HEAD")
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.url, int(r.headers["Content-Length"])


def fetch(url, dest, digest=None):   # digest: (hashlib name, hex) from primary.xml
    def ok(data):
        return hashlib.new(digest[0], data).hexdigest() == digest[1]
    if digest and os.path.exists(dest) and ok(open(dest, "rb").read()):
        return "cached"
    url, size = final_url(url)
    if size < CHUNK_MIN:
        data = get(url)
    else:
        step = -(-size // PARTS)
        ranges = [(s, min(s + step, size) - 1) for s in range(0, size, step)]
        with cf.ThreadPoolExecutor(PARTS) as ex:
            data = b"".join(ex.map(lambda r: get(url, r), ranges))
    if len(data) != size:
        sys.exit(f"{dest}: got {len(data)} of {size} bytes")
    if digest and not ok(data):
        sys.exit(f"{dest}: {digest[0]} mismatch")
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest + ".part", "wb") as f:
        f.write(data)
    os.replace(dest + ".part", dest)
    return f"{size / 1e6:.1f} MB"


def mirror(project):
    base, out = BASE.format(project), os.path.join(OUT, project)
    repomd = get(base + "repodata/repomd.xml")
    meta = ["repodata/repomd.xml.asc", "repodata/repomd.xml.key"]
    meta += re.findall(rb'<location href="([^"]+)"', repomd)
    meta = [m.decode() if isinstance(m, bytes) else m for m in meta]
    prim = next(m for m in meta if re.search(r"primary\.xml\.gz$", m))
    for m in meta:
        fetch(base + m, os.path.join(out, m))
    xml = gzip.decompress(open(os.path.join(out, prim), "rb").read()).decode()
    pkgs = re.findall(r'<checksum type="(sha\d+)" pkgid="YES">([0-9a-f]+)</checksum>.*?<location href="([^"]+)"',
                      xml, re.S)
    for typ, hexd, loc in pkgs:
        if loc.startswith("src/") or re.search(r"-(devel|debuginfo|debugsource)-", loc):
            continue
        print(f"  {project}/{loc}: {fetch(base + loc, os.path.join(out, loc), (typ, hexd))}", flush=True)
    # Written last, so a half-done mirror never has a repomd.xml.
    with open(os.path.join(out, "repodata/repomd.xml"), "wb") as f:
        f.write(repomd)


for p in sys.argv[1:] or ["Core", "Gaming", "Kernel"]:
    print(f"== {p}", flush=True)
    mirror(p)
