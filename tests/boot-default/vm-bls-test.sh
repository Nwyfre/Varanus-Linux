#!/bin/bash
# SPDX-License-Identifier: MIT
# Default boot kernel on systemd-boot and grub2-bls (sdbootutil, Boot Loader Specification
# entries, one per kernel and snapshot): does `varanus-secureboot default` keep the
# preferred flavor the default when Tumbleweed sets its own (sdbootutil
# set-default-snapshot: the newest version), take a one-shot boot of another flavor as a
# pick, and leave snapshot boots and rollbacks alone? Secure Boot off; btrfs + snapper.
#   1. kernel-cachyos added, preference set to default         -> kernel-default 7.3.7
#   2. kernel-default 7.3.5 installed (Tumbleweed sets the top
#      entry, kernel-cachyos 7.3.7-4)                          -> kernel-default 7.3.7
#   3. reboot                                                  -> 7.3.7-1-default, no pick
#   4. snapshot N; one-shot boot of its kernel-cachyos entry   -> unit changes nothing
#   5. reboot                                                  -> 7.3.7-1-default, no pick
#   6. snapper rollback N (sdbootutil sets the new root's top
#      entry, kernel-cachyos), reboot                          -> not a pick, back to default
#   7. reboot                                                  -> 7.3.7-1-default
#   8. one-shot boot of kernel-cachyos                         -> a pick: preference cachyos
# LOADER=sdboot (default) or LOADER=grub-bls picks the Minimal-VM image.
# Runs on the host (QEMU only). Inputs, under build-out/:
#   secureboot/varanus-secureboot-*.noarch.rpm   tools/local-build secureboot
#   obs-kernel/kernel-cachyos-*.x86_64.rpm        see tests/kernel-cachyos/signing-check.sh
#   history/kernel-default-7.3.5-1.1.x86_64.rpm   see vm-update-test.sh
#   vm/tw-kvm-$LOADER.qcow2   download.opensuse.org/tumbleweed/appliances/
#                             openSUSE-Tumbleweed-Minimal-VM.x86_64-kvm-and-xen-$LOADER.qcow2
#   vm/ovmf/                  see tests/kernel-cachyos/vm-boot-test.sh
# Usage: [LOADER=sdboot|grub-bls] [HELPER=<other varanus-secureboot rpm>] \
#          tests/boot-default/vm-bls-test.sh
# Logs: build-out/vm/default-bls-$LOADER/. Results: docs/research/boot-default.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

LOADER=${LOADER:-sdboot}
case $LOADER in sdboot) PORT=${PORT:-2235} ;; grub-bls) PORT=${PORT:-2236} ;;
  *) echo "LOADER must be sdboot or grub-bls" >&2; exit 2 ;; esac
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
W=build-out/vm/default-bls-$LOADER SB=0 SEED=combustion SIZE=24G
# shellcheck disable=SC2034
BASE=${BASE:-build-out/vm/tw-kvm-$LOADER.qcow2}
helper=${HELPER:-$(ls build-out/secureboot/varanus-secureboot-*.noarch.rpm)} || exit 1
kernel=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
old=build-out/history/kernel-default-7.3.5-1.1.x86_64.rpm
[ -f "$old" ] || { echo "missing $old" >&2; exit 1; }
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

STATE=/var/lib/varanus-secureboot/default-kernel
pref() { g "sed -n 's/^flavor=//p' $STATE"; }
entry() {   # entry RELEASE [SNAPSHOT]: the boot entry id of that kernel
  g "sdbootutil list-kernels ${2:-} 2>/dev/null | sed -n 's|^ok /.*/modules/$1/vmlinuz -> ||p'"
}
current() { g "sdbootutil get-default 2>/dev/null"; }
settle() {
  for _ in $(seq 30); do
    g "systemctl is-active -q varanus-secureboot-default.service" || break; sleep 1
  done
  sleep 2
}
expect_default() {   # expect_default WHAT RELEASE
  local want; want=$(entry "$2")
  [ -n "$want" ] && [ "$(current)" = "$want" ] && ok "$1: default is $2 ($want)" \
    || bad "$1: default '$(current)', expected $2 (${want:-no entry})"
}
expect_boot() {   # expect_boot WHAT RELEASE
  [ "$(g uname -r)" = "$2" ] && ok "$1: booted $2" || bad "$1: booted $(g uname -r), expected $2"
}
expect_pref() {   # expect_pref WHAT FLAVOR
  [ "$(pref)" = "$2" ] && ok "$1: preference $2" || bad "$1: preference '$(pref)', expected $2"
}
journal() { g "journalctl -b -u varanus-secureboot-default.service -o cat -q --no-pager | grep '^default:'"; }
show_journal() { journal | sed 's/^/    journal: /'; }
no_pick() {   # no_pick WHAT
  if grep -q 'picked from the boot menu' <<<"$(journal)"; then bad "$1: counted as a pick"
  else ok "$1: not counted as a pick"; fi
}
oneshot() {   # oneshot ID: boot that entry once, as a pick from the boot menu would
  g "bootctl set-oneshot '$1'" || { bad "bootctl set-oneshot $1"; exit 1; }
  reboot_vm >/dev/null || exit 1
}

echo "== boot 1: Tumbleweed Minimal-VM ($LOADER), Secure Boot off"
wait_ssh || exit 1
lt=$(g "sed -n 's/^LOADER_TYPE=\"\\{0,1\\}\\([^\"]*\\)\"\\{0,1\\}\$/\\1/p' /etc/sysconfig/bootloader")
echo "  LOADER_TYPE=$lt, $(g "rpm -q sdbootutil")"
kd=$(g "ls /usr/lib/modules | grep -- '-default\$' | sort -V | tail -1")
gput "$helper" "$kernel" "$old" || exit 1
# zypper exits non-zero: kernel-cachyos's own cert %post fails while root is locked.
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$helper") /root/$(basename "$kernel")" \
  >"$W/install.log" 2>&1
g "rpm -q varanus-secureboot kernel-cachyos" >/dev/null && ok "helper + kernel-cachyos installed" \
  || { bad "install"; tail -20 "$W/install.log"; exit 1; }
settle
kc=$(g "ls /usr/lib/modules | grep -- '-cachyos\$' | sort -V | tail -1")
echo "  kernels: $kd, $kc"
expect_default "preference cachyos" "$kc"
g "sed -i 's/^flavor=.*/flavor=default/' $STATE && varanus-secureboot default" | sed 's/^/    /'
expect_default "preference default" "$kd"

echo "== kernel-default 7.3.5 installed (Tumbleweed sets its top entry as the default)"
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$old")" >"$W/install-old.log" 2>&1
g "rpm -q kernel-default-7.3.5-1.1" >/dev/null && ok "kernel-default 7.3.5 installed" \
  || { bad "kernel-default 7.3.5 not installed"; tail -20 "$W/install-old.log"; exit 1; }
settle
grep -n 'set-default\|Setting default' "$W/install-old.log" | sed 's/^/    zypper: /'
expect_default "after the install" "$kd"

echo "== boot 3: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "default" "$kd"
no_pick "boot 3"
expect_pref "boot 3" default

echo "== boot 4: snapshot N, its kernel-cachyos entry once"
snap=$(g "snapper create -p -d 'varanus test snapshot'")
sid=$(entry "$kc" "$snap")
[ -n "$sid" ] && ok "snapshot $snap has a kernel-cachyos entry ($sid)" \
  || { bad "no kernel-cachyos entry for snapshot $snap"; g "sdbootutil list-entries | cat"; exit 1; }
before=$(g "cat $STATE")
oneshot "$sid"
expect_boot "snapshot $snap" "$kc"
echo "  root: $(g "findmnt -no FSROOT /"), cmdline: $(g "grep -o 'rootflags=[^ ]*' /proc/cmdline")"
g "test -w /" && bad "/ is writable in the snapshot" || ok "/ is read-only (the fallback test)"
show_journal
grep -q 'booted from a snapshot' <<<"$(journal)" && ok "unit recognized the snapshot boot" \
  || bad "unit didn't report a snapshot boot"
g "systemctl is-failed -q varanus-secureboot-default.service" \
  && bad "unit failed on the snapshot boot" || ok "unit didn't fail"
[ "$(g "cat $STATE")" = "$before" ] && ok "state file unchanged" \
  || bad "state file changed: $(g "cat $STATE" | tr '\n' ' ')"

echo "== boot 5: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "after the snapshot boot" "$kd"
no_pick "boot 5"
expect_pref "boot 5" default

echo "== boot 6: snapper rollback $snap, no key press"
g "snapper --no-dbus rollback $snap" >"$W/rollback.log" 2>&1 \
  && ok "snapper rollback $snap" || { bad "snapper rollback"; cat "$W/rollback.log"; exit 1; }
echo "  default after the rollback: $(current)"
reboot_vm >/dev/null || exit 1
echo "  booted $(g uname -r), root $(g "findmnt -no FSROOT /")"
show_journal
no_pick "boot 6"
expect_pref "boot 6" default
expect_default "boot 6" "$kd"

echo "== boot 7: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "after the rollback" "$kd"
no_pick "boot 7"

echo "== boot 8: kernel-cachyos once (a pick)"
oneshot "$(entry "$kc")"
expect_boot "picked entry" "$kc"
show_journal
expect_pref "a pick after the rollback" cachyos
expect_default "boot 8" "$kc"

echo "fails: $fails (logs in $W)"
exit "$fails"
