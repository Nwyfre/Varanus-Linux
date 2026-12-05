#!/bin/bash
# SPDX-License-Identifier: MIT
# Build kernel-cachyos's .config in a kernel source tree: CachyOS base + Varanus overlay,
# plus the values the spec computes, then check that every overlay line survived.
# Used by kernel-cachyos.spec (%prep); also runnable by hand on an extracted tree.
#   apply-config.sh <srctree> <config.cachyos> <config.varanus> <localversion> <x86-64-version> [<module-sig-key>]
set -euo pipefail
src=$1 base=$2 overlay=$3 localversion=$4 march=$5 sigkey=${6:-}
cd "$src"
cp "$base" .config
scripts/kconfig/merge_config.sh -m .config "$overlay"
args=(--set-str LOCALVERSION "$localversion" --set-val X86_64_VERSION "$march")
[ -n "$sigkey" ] && args+=(--set-str MODULE_SIG_KEY "$sigkey")
scripts/config "${args[@]}"
make -s olddefconfig

# Every overlay option must end up as written: "=value" lines exactly, "is not set"
# lines must not be =y/=m (an option kconfig hides is fine as "not set").
bad=0
while IFS= read -r line; do
  if [[ $line =~ ^(CONFIG_[A-Za-z0-9_]+)=(.*)$ ]]; then
    grep -qxF -- "$line" .config || { echo "config: wanted '$line', got '$(grep -E "^(# )?${BASH_REMATCH[1]}[= ]" .config || echo absent)'" >&2; bad=1; }
  elif [[ $line =~ ^#\ (CONFIG_[A-Za-z0-9_]+)\ is\ not\ set$ ]]; then
    ! grep -qE "^${BASH_REMATCH[1]}=[ym]$" .config || { echo "config: wanted ${BASH_REMATCH[1]} unset, got '$(grep -E "^${BASH_REMATCH[1]}=" .config)'" >&2; bad=1; }
  fi
done < "$overlay"
for want in "CONFIG_LOCALVERSION=\"$localversion\"" "CONFIG_X86_64_VERSION=$march"; do
  grep -qxF -- "$want" .config || { echo "config: wanted '$want'" >&2; bad=1; }
done
exit $bad
