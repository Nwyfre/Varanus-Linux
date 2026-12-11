#!/bin/bash
# SPDX-License-Identifier: MIT
# PROTOTYPE for the "Recommends drift" job (roadmap Phase 2). Solves from an empty
# --installroot: stock Tumbleweed KDE (Agama tumbleweed.yaml patterns, Recommends on) vs the
# Varanus set (onlyRequires). 2026-12-11: ~2 s per side; 2237 vs 1617 packages, raw diff 1036.
# Next: cut the diff to packages some stock package Recommends by name (dumpsolv from
# libsolv-tools; the base image also needs gawk), add a reviewed baseline, then the workflow.
# Run: docker run --rm -v "$PWD/tests/recommends-drift:/t:ro" opensuse/tumbleweed bash /t/proto.sh
# shellcheck disable=SC2086  # $flag and $common are word-split on purpose
set -uo pipefail
zypper -n -q ar -G -p 90 https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/ vcore
zypper -n -q ar -G -p 90 https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Gaming/x86_64_v3/ vgaming
zypper -n -q --gpg-auto-import-keys ref >/dev/null 2>&1
common="kernel-default snapper btrfsprogs grub2-x86_64-efi shim NetworkManager openSUSE-repos-Tumbleweed sudo-policy-wheel-auth-self"
solve() { # solve <out> <recommends flag> <items...>
  local out=$1 flag=$2; shift 2; local R; R=$(mktemp -d)
  local x rc=0; x=$(zypper -n -x --installroot "$R" in -D $flag "$@" 2>&1) || rc=$?
  if (( rc )); then echo "FAILED $out rc=$rc"; grep -oE '<message type="error">[^<]*|<description>[^<]*' <<<"$x" | head; fi
  sed -n '/<to-install>/,/<\/to-install>/ s/.*<solvable type="\([^"]*\)" name="\([^"]*\)".*/\1:\2/p' <<<"$x" \
    | sed 's/^package://' | sort -u > "$out"
  echo "$out: $(wc -l < "$out")"
}
time solve /tmp/stock --recommends pattern:enhanced_base pattern:kde pattern:selinux os-prober $common
time solve /tmp/var --no-recommends pattern:selinux pattern:kde varanus-base varanus-gaming openssh-server lact $common
echo "== stock - varanus: $(comm -23 /tmp/stock /tmp/var | wc -l)"
comm -23 /tmp/stock /tmp/var | tr '\n' ' '
echo; echo "== varanus - stock: $(comm -13 /tmp/stock /tmp/var | wc -l)"
comm -13 /tmp/stock /tmp/var | tr '\n' ' '
