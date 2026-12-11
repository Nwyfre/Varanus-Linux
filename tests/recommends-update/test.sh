#!/bin/bash
# SPDX-License-Identifier: MIT
# Does a real update (not "zypper in -f") bring back a package the user removed, when
# the updated package Recommends it? Stock zypp settings (recommends on).
# See docs/research/recommends-update.md.
# Run: docker run --rm -v "$PWD/tests/recommends-update:/t:ro" opensuse/tumbleweed bash /t/test.sh
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf   # behave like a stock desktop install
zypper -n -q in rpm-build createrepo_c >/dev/null 2>&1 || { echo "setup failed"; exit 1; }

mk() { # mk <repo> <name> <version> [spec lines...]
  local repo=$1 name=$2 ver=$3; shift 3
  local spec=/tmp/$name-$ver.spec
  { printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: t\nLicense: MIT\nBuildArch: noarch\n' "$name" "$ver"
    printf '%s\n' "$@"
    printf '%%description\nt\n%%files\n'; } > "$spec"
  rpmbuild -bb -D "_rpmdir /repos/$repo" "$spec" >/dev/null 2>&1 || echo "build failed: $name"
}
# v1: meta (a plain package) and pat (a pattern package) each recommend two packages.
for r in r1 r2; do for p in leaf-a leaf-b leaf-p1 leaf-p2 other; do mk $r $p 1; done; done
mk r1 meta 1 'Recommends: leaf-a' 'Recommends: leaf-b'
mk r1 patterns-test-pat 1 'Provides: pattern() = testpat' 'Recommends: leaf-p1' 'Recommends: leaf-p2'
# v2: same Recommends plus one new one (leaf-new / leaf-pnew).
mk r2 leaf-new 1; mk r2 leaf-pnew 1
mk r2 meta 2 'Recommends: leaf-a' 'Recommends: leaf-b' 'Recommends: leaf-new'
mk r2 patterns-test-pat 2 'Provides: pattern() = testpat' 'Recommends: leaf-p1' \
  'Recommends: leaf-p2' 'Recommends: leaf-pnew'
for r in r1 r2; do createrepo_c -q /repos/$r; zypper -n -q ar -G -p 1 "dir:/repos/$r" $r; done
zypper -n -q mr -d r2 >/dev/null; zypper -n -q --gpg-auto-import-keys refresh >/dev/null 2>&1

zypper -n -q in meta patterns-test-pat >/dev/null 2>&1
echo "[v1 install pulled] -> $(rpm -q --qf '%{NAME} ' leaf-a leaf-b leaf-p1 leaf-p2 2>/dev/null)"
zypper -n -q rm leaf-a leaf-p1 >/dev/null 2>&1   # the user removes one from each
echo "[after user removal] -> $(rpm -q leaf-a leaf-p1 2>&1 | tr '\n' ' ')"
zypper -n -q mr -e r2 >/dev/null; zypper -n -q refresh >/dev/null 2>&1

newpkgs() { "$@" 2>&1 | awk '/NEW package/{f=1;next} /^$/{f=0} f' | tr -s ' \n' ' '; }
case_() { printf '  [%s] -> new: %s\n' "$1" "$(newpkgs "${@:2}")"; }
echo "== v2 available (removed: leaf-a, leaf-p1; new recommends: leaf-new, leaf-pnew)"
case_ "zypper dup"                     zypper -n dup -D
case_ "zypper up"                      zypper -n up -D
case_ "zypper in other (unrelated)"    zypper -n in -D other
case_ "zypper in -f meta (old test)"   zypper -n in -f -D meta
case_ "zypper in -t pattern testpat"   zypper -n in -D -t pattern testpat
case_ "zypper inr"                     zypper -n inr -D
case_ "zypper verify"                  zypper -n verify -D
echo "== same, after the real update (zypper dup applied), v2 installed:"
zypper -n -q dup >/dev/null 2>&1
echo "  installed now: $(rpm -q --qf '%{NAME}-%{VERSION} ' meta patterns-test-pat leaf-a leaf-p1 leaf-new leaf-pnew 2>/dev/null)"
case_ "zypper dup again"               zypper -n dup -D
case_ "zypper inr"                     zypper -n inr -D
