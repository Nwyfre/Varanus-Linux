#!/bin/bash
# SPDX-License-Identifier: MIT
# Default boot kernel under Secure Boot on systemd-boot and grub2-bls (shim, Microsoft
# keys, root locked), as vm-unit-test.sh does for classic GRUB:
#   1. kernel-cachyos installed, cert not enrolled -> default is kernel-default
#   2. reboot                                      -> boots kernel-default, preference cachyos
#   3. one-shot boot of the unenrolled kernel-cachyos (what the safety net avoids): recorded,
#      the VM is reset if it doesn't come back
#   4. cert enrolled (helper + MokManager)         -> default returns to kernel-cachyos
#   5. reboot                                      -> boots kernel-cachyos
# LOADER=sdboot (default) or LOADER=grub-bls picks the Minimal-VM image (see vm-bls-test.sh).
# Runs on the host (QEMU only). Inputs, under build-out/:
#   secureboot/varanus-secureboot-*.noarch.rpm   tools/local-build secureboot
#   obs-kernel/kernel-cachyos-*.x86_64.rpm        see tests/kernel-cachyos/signing-check.sh
#   vm/tw-kvm-$LOADER.qcow2, vm/ovmf/             see vm-bls-test.sh
# Usage: [LOADER=sdboot|grub-bls] [HELPER=<other varanus-secureboot rpm>] \
#          tests/boot-default/vm-bls-sb-test.sh
# Logs and screenshots: build-out/vm/default-bls-sb-$LOADER/. Results: docs/research/boot-default.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

LOADER=${LOADER:-sdboot}
case $LOADER in sdboot) PORT=${PORT:-2238} ;; grub-bls) PORT=${PORT:-2239} ;;
  *) echo "LOADER must be sdboot or grub-bls" >&2; exit 2 ;; esac
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
W=build-out/vm/default-bls-sb-$LOADER SB=1 MOKPW=varanus7 SEED=combustion SIZE=24G
# shellcheck disable=SC2034
BASE=${BASE:-build-out/vm/tw-kvm-$LOADER.qcow2}
helper=${HELPER:-$(ls build-out/secureboot/varanus-secureboot-*.noarch.rpm)} || exit 1
kernel=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

STATE=/var/lib/varanus-secureboot/default-kernel
pref() { g "sed -n 's/^flavor=//p' $STATE"; }
entry() { g "sdbootutil list-kernels 2>/dev/null | sed -n 's|^ok /.*/modules/$1/vmlinuz -> ||p'"; }
current() { g "sdbootutil get-default 2>/dev/null"; }
settle() {
  for _ in $(seq 30); do
    g "systemctl is-active -q varanus-secureboot-default.service" || break; sleep 1
  done
  sleep 2
}
expect_default() {   # expect_default WHAT RELEASE
  local want; want=$(entry "$2")
  [ -n "$want" ] && [ "$(current)" = "$want" ] && ok "$1: default is $2" \
    || bad "$1: default '$(current)', expected $2 (${want:-no entry})"
}
expect_boot() {   # expect_boot WHAT RELEASE
  [ "$(g uname -r)" = "$2" ] && ok "$1: booted $2" || bad "$1: booted $(g uname -r), expected $2"
  grep -qx success <<<"$(g "systemctl show -p Result --value varanus-secureboot-default.service")" \
    && ok "$1: default service ran at boot" || bad "$1: default service failed"
}
expect_pref() {   # expect_pref WHAT FLAVOR
  [ "$(pref)" = "$2" ] && ok "$1: preference $2" || bad "$1: preference '$(pref)', expected $2"
}
journal() { g "journalctl -b -u varanus-secureboot-default.service -o cat -q --no-pager | grep '^default:'" | sed 's/^/    journal: /'; }

echo "== boot 1: Tumbleweed Minimal-VM ($LOADER), Secure Boot on, root locked"
wait_ssh || exit 1
g "usermod -p '!*' root"
kd=$(g "ls /usr/lib/modules | grep -- '-default\$' | sort -V | tail -1")
gput "$helper" "$kernel" || exit 1
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$helper")" >"$W/install-helper.log" 2>&1 \
  && ok "helper installed" || { bad "helper install"; tail -20 "$W/install-helper.log"; exit 1; }
g "mokutil --sb-state" | sed 's/^/  /'   # mokutil arrives with the helper
# zypper exits non-zero: kernel-cachyos's own cert %post fails while root is locked.
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$kernel")" >"$W/install-kernel.log" 2>&1
kc=$(g "ls /usr/lib/modules | grep -- '-cachyos\$' | sort -V | tail -1")
[ -n "$kc" ] && ok "kernel-cachyos $kc installed" || { bad "kernel-cachyos not installed"; exit 1; }
settle; journal
expect_default "cert not enrolled" "$kd"
expect_pref "cert not enrolled" cachyos

echo "== boot 2: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "unenrolled kernel-cachyos" "$kd"
expect_pref "safety net isn't a pick" cachyos

echo "== boot 3: the unenrolled kernel-cachyos once (observation)"
g "bootctl set-oneshot '$(entry "$kc")'"
n=$(firmware_starts); g systemctl reboot
timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
sleep 8; shot unenrolled-1; sleep 10; shot unenrolled-2
if g true 2>/dev/null || { sleep 60; g true 2>/dev/null; }; then
  echo "  came back by itself: booted $(g uname -r) (screens: $W/unenrolled-{1,2}.ppm)"
else
  echo "  no ssh after ~80 s: stuck (screens: $W/unenrolled-{1,2}.ppm); resetting the VM"
  mon system_reset
fi
wait_ssh >/dev/null || exit 1
expect_boot "after the unenrolled attempt" "$kd"
journal
expect_pref "after the unenrolled attempt" cachyos

echo "== enroll the cert, boot 4 through MokManager"
g "printf '%s\n%s\n' $MOKPW $MOKPW | varanus-secureboot" >"$W/enroll.log" 2>&1 || bad "helper exit $?"
reboot_vm mok >/dev/null || exit 1
expect_boot "after MokManager (default was still kernel-default)" "$kd"
journal
expect_default "cert enrolled" "$kc"

echo "== boot 5: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "enrolled kernel-cachyos" "$kc"
expect_pref "boot 5" cachyos
g "varanus-secureboot status" | sed 's/^/    /'

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
