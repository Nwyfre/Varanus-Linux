#!/bin/bash
# SPDX-License-Identifier: MIT
# Run kernel-cachyos's %prep in a throwaway Tumbleweed container: fetch the #!RemoteAsset
# sources and check their digests (as OBS does), then rpmbuild -bp, which checks the PGP
# signature, applies every patch with fuzz 0, applies config.varanus (apply-config.sh)
# and compares `make kernelrelease`. The spec's BuildRequires are installed first, so
# kconfig sees the same toolchain (gcc, pahole) as on OBS.
# Used by .github/workflows/kernel-bump.yml before a bump is pushed. Run from the repo root:
#   docker run --rm -v "$PWD/kernel-cachyos:/pkg:ro" -v "$PWD/tests/kernel-cachyos:/t:ro" \
#     opensuse/tumbleweed bash /t/prep-check.sh
# About 3 GB of downloads and disk.
set -euo pipefail
PKG=${1:-/pkg}
TOP=/tmp/top
fail() { echo "[prep-check] -> FAIL: $*"; exit 1; }

zypper -n -q ref >/dev/null
zypper -n -q in rpm-build curl >/dev/null || fail "installing rpm-build"
mkdir -p "$TOP/SOURCES" "$TOP/SPECS"
cp -a "$PKG"/. "$TOP/SOURCES/"
mv "$TOP/SOURCES/kernel-cachyos.spec" "$TOP/SPECS/"
SPEC=$TOP/SPECS/kernel-cachyos.spec

mapfile -t breq < <(rpmspec -q --buildrequires "$SPEC")
zypper -n -q in "${breq[@]}" >/dev/null || fail "installing BuildRequires"

# Each "#!RemoteAsset: sha256:<hex>" belongs to the next Source line. rpmspec -P drops
# comments, so pair digests with Source tags in the raw spec and take the URLs, with
# macros expanded, from rpmspec -P.
awk '/^#!RemoteAsset: sha256:/ { d = $2; sub(/^sha256:/, "", d); next }
     d != "" && /^Source[0-9]*:/ { sub(/:$/, "", $1); print d, $1; d = "" }' "$SPEC" |
  while read -r digest tag; do
    echo "$digest $(rpmspec -P "$SPEC" | awk -v t="$tag:" '$1 == t { print $2; exit }')"
  done >"$TOP/assets"
[ -s "$TOP/assets" ] || fail "no #!RemoteAsset sources found"
while read -r digest url; do
  f=$TOP/SOURCES/${url##*/}
  curl -fsSL --retry 3 -o "$f" "$url" || fail "download $url"
  echo "$digest  $f" | sha256sum -c --quiet - || fail "sha256 of ${url##*/}"
  echo "  fetched ${url##*/}: sha256 OK"
done <"$TOP/assets"

if rpmbuild -bp --nodeps --define "_topdir $TOP" "$SPEC" >"$TOP/prep.log" 2>&1; then
  grep -m1 "Good signature" "$TOP/prep.log" | sed 's/^/  /' || true
  tree=$(dirname "$(find "$TOP/BUILD" -maxdepth 3 -name Kbuild -path '*cachyos-*' | head -1)")
  echo "  make kernelrelease: $(make -s -C "$tree" kernelrelease)"
  # %autosetup applies patches silently: prove they are all in the tree by reversing them,
  # last first (later patches touch lines of earlier ones). The tree is thrown away.
  n=0
  for p in $(printf '%s\n' "$TOP"/SOURCES/[0-9][0-9][0-9][0-9]-*.patch | sort -r); do
    patch -d "$tree" -R -p1 -s --fuzz=0 <"$p" >/dev/null || fail "${p##*/} is not applied"
    n=$((n + 1))
  done
  echo "  patches applied (all reverse cleanly): $n"
  echo "[prep-check] -> PASS"
else
  tail -30 "$TOP/prep.log"
  fail "rpmbuild -bp"
fi
