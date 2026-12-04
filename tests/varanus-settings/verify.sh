#!/bin/bash
# SPDX-License-Identifier: MIT
# Check on a booted system (VM or hardware) that varanus-settings took effect.
#   bash tests/varanus-settings/verify.sh
# Read-only; no root needed.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
is() { [[ $1 == "$2" ]]; }

check "vm.max_map_count = 1048576 (is $(sysctl -n vm.max_map_count))" is "$(sysctl -n vm.max_map_count)" 1048576

if [[ -e /proc/sys/kernel/split_lock_mitigate ]]; then
  v=$(sysctl -n kernel.split_lock_mitigate)
  check "kernel.split_lock_mitigate = 0 (is $v)" is "$v" 0
else
  echo "SKIP: kernel.split_lock_mitigate not present on this kernel/CPU"
fi

check "/dev/ntsync exists" test -c /dev/ntsync

found_hdd=0
for q in /sys/block/*/queue; do
  dev=${q%/queue}; dev=${dev##*/}
  case $dev in loop*|dm-*|vd*|xvd*) continue ;; esac
  [[ $(cat "$q/rotational") == 1 ]] || continue
  [[ $(cat "$q/zoned" 2>/dev/null || echo none) == none ]] || continue
  found_hdd=1
  check "$dev (rotational) uses bfq: $(cat "$q/scheduler")" grep -q '\[bfq\]' "$q/scheduler"
done
[[ $found_hdd == 1 ]] || echo "SKIP: no rotational disks"
exit $fail
