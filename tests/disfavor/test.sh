#!/bin/bash
# SPDX-License-Identifier: MIT
# Would libsolv's "disfavor" or "excludefromweak" job make a user's removal stick with
# Recommends on, yet still let the package in when something Requires it? libzypp doesn't
# use either job today, so this replays zypper's own solver testcases through testsolv
# with the job added. See docs/research/disfavor.md.
# Run: docker run --rm -v "$PWD/tests/disfavor:/t:ro" opensuse/tumbleweed bash /t/test.sh
Z=zypper
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf   # behave like a stock desktop install
$Z -n -q in rpm-build createrepo_c libsolv-tools >/dev/null 2>&1 || { echo "setup failed"; exit 1; }

mk() { # mk <repo> <name> <version> [spec lines...]
  local repo=$1 name=$2 ver=$3; shift 3
  local spec=/tmp/$name-$ver.spec
  { printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: t\nLicense: MIT\nBuildArch: noarch\n' "$name" "$ver"
    printf '%s\n' "$@"
    printf '%%description\nt\n%%files\n'; } > "$spec"
  rpmbuild -bb -D "_rpmdir /repos/$repo" "$spec" >/dev/null 2>&1 || echo "build failed: $name"
}
# Same packages as tests/recommends-update, plus "needy" in r2, which Requires leaf-a.
for r in r1 r2; do for p in leaf-a leaf-b leaf-p1 leaf-p2 other; do mk $r $p 1; done; done
mk r1 meta 1 'Recommends: leaf-a' 'Recommends: leaf-b'
mk r1 patterns-test-pat 1 'Provides: pattern() = testpat' 'Recommends: leaf-p1' 'Recommends: leaf-p2'
mk r2 leaf-new 1; mk r2 leaf-pnew 1
mk r2 meta 2 'Recommends: leaf-a' 'Recommends: leaf-b' 'Recommends: leaf-new'
mk r2 patterns-test-pat 2 'Provides: pattern() = testpat' 'Recommends: leaf-p1' \
  'Recommends: leaf-p2' 'Recommends: leaf-pnew'
mk r2 needy 1 'Requires: leaf-a'
for r in r1 r2; do createrepo_c -q /repos/$r; $Z -n -q ar -G -p 1 "dir:/repos/$r" $r; done
$Z -n -q mr -d r2 >/dev/null; $Z -n -q --gpg-auto-import-keys refresh >/dev/null 2>&1
$Z -n -q in meta patterns-test-pat >/dev/null 2>&1
$Z -n -q rm leaf-a leaf-p1 >/dev/null 2>&1   # the user removes one from each
echo "[setup] installed: $(rpm -q --qf '%{NAME} ' meta patterns-test-pat leaf-a leaf-b leaf-p1 leaf-p2 2>/dev/null)"
$Z -n -q mr -e r2 >/dev/null; $Z -n -q refresh >/dev/null 2>&1

# testcase NAME ZYPPER-ARGS...: zypper's solver testcase for that command (dry run).
TC=/var/log/zypper.solverTestCase
testcase() {
  local name=$1; shift
  rm -rf "$TC"; $Z -n "$@" > "/tmp/$name.out" 2>&1 || tail -5 "/tmp/$name.out"
  rm -rf "/tc-$name"; cp -a "$TC" "/tc-$name"
  echo "[$name] zypper solverflags: $(grep '^solverflags' "/tc-$name/testcase.t" | cut -d' ' -f2-)"
}
# replay NAME LABEL [JOB...]: add the jobs, print which leaf/needy packages get installed.
replay() {
  local name=$1 label=$2; shift 2
  local d="/tc-$name" t; t=$(mktemp -p "/tc-$name" XXXX.t)
  { grep -v '^result' "$d/testcase.t"; printf '%s\n' "$@"
    echo 'result transaction,problems <inline>'; } > "$t"
  local res; res=$(cd "$d" && testsolv "$(basename "$t")" 2>&1)
  local inst; inst=$(sed -n 's/^+install \(leaf-[a-z0-9]*\|needy\)-[0-9].*/\1/p' <<<"$res" | sort | tr '\n' ' ')
  local prob; prob=$(grep -c '^+problem' <<<"$res")
  printf '  [%-6s %-34s] -> installs: %s%s\n' "$name" "$label" "${inst:-nothing}" \
    "$( ((prob)) && echo " PROBLEMS: $prob")"
}

testcase dup dup -D --debug-solver
testcase up up -D --debug-solver
testcase needy in -D --debug-solver needy
echo "== removed: leaf-a (meta), leaf-p1 (pattern). New in v2: leaf-new, leaf-pnew. needy Requires leaf-a."
for n in dup up needy; do
  replay $n "baseline (zypper as is)"
  replay $n "disfavor leaf-a leaf-p1"        "job disfavor name leaf-a" "job disfavor name leaf-p1"
  replay $n "excludefromweak leaf-a leaf-p1" "job excludefromweak name leaf-a" "job excludefromweak name leaf-p1"
done
