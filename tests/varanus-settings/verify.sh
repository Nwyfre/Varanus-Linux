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

check "vm.swappiness = 100 (is $(sysctl -n vm.swappiness))" is "$(sysctl -n vm.swappiness)" 100
check "vm.page-cluster = 0 (is $(sysctl -n vm.page-cluster))" is "$(sysctl -n vm.page-cluster)" 0
check "zram0 is an active swap device" grep -q '^/dev/zram0 ' /proc/swaps
if [[ -r /sys/block/zram0/comp_algorithm ]]; then
  check "zram0 uses zstd: $(cat /sys/block/zram0/comp_algorithm)" grep -q '\[zstd\]' /sys/block/zram0/comp_algorithm
  mem_kib=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
  zram_kib=$(( $(cat /sys/block/zram0/disksize) / 1024 ))
  # zram-generator computes "ram" in MiB, so allow up to 1 MiB of rounding.
  check "zram0 size = RAM (${zram_kib} KiB vs ${mem_kib} KiB)" test $(( mem_kib - zram_kib )) -lt 1024 -a $(( zram_kib - mem_kib )) -lt 1024
fi

check "scx.service is active" systemctl -q is-active scx.service
if [[ -r /sys/kernel/sched_ext/state ]]; then
  check "sched_ext state: $(cat /sys/kernel/sched_ext/state)" is "$(cat /sys/kernel/sched_ext/state)" enabled
  echo "INFO: sched_ext scheduler: $(cat /sys/kernel/sched_ext/root/ops 2>/dev/null || echo unknown)"
else
  echo "FAIL: /sys/kernel/sched_ext missing (kernel without CONFIG_SCHED_CLASS_EXT?)"; fail=1
fi

check "vm.dirty_ratio = 10 (is $(sysctl -n vm.dirty_ratio))" is "$(sysctl -n vm.dirty_ratio)" 10
check "vm.dirty_background_ratio = 3 (is $(sysctl -n vm.dirty_background_ratio))" \
  is "$(sysctl -n vm.dirty_background_ratio)" 3
# Slow disks get a per-device dirty cap (61-varanus-writeback.rules). Its max_bytes reads
# back as a share of the moving global limit, so only strict_limit is checked exactly.
found_slow=0
for b in /sys/block/*/bdi; do
  dev=${b%/bdi}; dev=${dev##*/}
  case $dev in loop*|dm-*|zram*|vd*|xvd*|sr*) continue ;; esac
  bus=$(udevadm info -q property -n "$dev" 2>/dev/null | sed -n 's/^ID_BUS=//p')
  [[ $bus == usb || $(cat "/sys/block/$dev/removable") == 1 || \
     $(cat "/sys/block/$dev/queue/rotational") == 1 || $dev == mmcblk* ]] || continue
  found_slow=1
  check "$dev (slow disk${bus:+, $bus}) is capped: strict_limit=$(cat "$b/strict_limit")," \
    "max_bytes=$(($(cat "$b/max_bytes") / 1048576)) MiB" is "$(cat "$b/strict_limit")" 1
done
[[ $found_slow == 1 ]] || echo "SKIP: no USB, removable, rotational or SD/eMMC disks"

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
