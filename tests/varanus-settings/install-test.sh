#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test the built varanus-settings RPM in a throwaway Tumbleweed container.
# Run from the repo root after tools/local-build settings:
#   docker run --rm -v "$PWD/build-out/settings:/rpms:ro" -v "$PWD/tests/varanus-settings:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# Kernel-level effects (sysctl values, ntsync, schedulers) need a booted system: verify.sh.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# Captures output first: grep -q on a pipe would SIGPIPE zypper and trip pipefail.
# shellcheck disable=SC2329  # called indirectly via check
pulls_strace() { local out; out=$(zypper -n in -D htop 2>&1); grep -qw strace <<<"$out"; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null; }

zypper -n -q ref >/dev/null
# The container image ships its own onlyRequires drop-in; remove it so ours is tested.
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf
# htop recommends strace (docs/research/pattern-reinstall.md).
check "control: without a drop-in, zypper pulls htop's Recommends (strace)" pulls_strace

zypper -n -q --no-gpg-checks in -y /rpms/varanus-settings-*.noarch.rpm >/dev/null \
  || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-settings)"

check "50-varanus.conf: zypper no longer pulls Recommends" not pulls_strace

sysctl_cfg=$(systemd-analyze cat-config sysctl.d 2>/dev/null)
check "sysctl.d: vm.max_map_count = 1048576" grep -qx 'vm.max_map_count = 1048576' <<<"$sysctl_cfg"
check "sysctl.d: kernel.split_lock_mitigate = 0" grep -qx -- '-kernel.split_lock_mitigate = 0' <<<"$sysctl_cfg"
check "udev rule verifies" quiet udevadm verify --resolve-names=never /usr/lib/udev/rules.d/59-varanus-io-scheduler.rules
check "modules-load.d: ntsync" grep -qx ntsync /usr/lib/modules-load.d/60-varanus-ntsync.conf
check "rpm -V clean" rpm -V varanus-settings
exit $fail
