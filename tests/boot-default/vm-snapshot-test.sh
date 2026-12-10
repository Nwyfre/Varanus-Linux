#!/bin/bash
# SPDX-License-Identifier: MIT
# Snapshot boots and snapper rollback vs `varanus-secureboot default`: a snapshot booted
# from GRUB's "Start bootloader from a read-only snapshot" menu runs the kernel its own
# (frozen) grubenv names, and after `snapper rollback` the new root boots that kernel
# too. Neither is a pick from the boot menu. Secure Boot off; btrfs + snapper image.
#   1. kernel-cachyos + kernel-default; snapshot A taken while the default was
#      kernel-default, then the default set back to kernel-cachyos
#   2. reboot                                   -> cachyos, preference cachyos
#   3. boot snapshot A                          -> kernel-default; unit changes nothing
#   4. reboot                                   -> cachyos, no pick
#   5. boot snapshot A, snapper rollback, reboot -> kernel-default (A's grubenv); not a
#                                                 pick, default back to cachyos
#   6. reboot                                   -> cachyos, preference cachyos
#   7. pick kernel-default once (grub2-reboot)  -> still counts as a pick
# LAYOUT=flat (default, Varanus) or LAYOUT=submenu (stock Tumbleweed), as vm-unit-test.sh.
# Runs on the host (QEMU only). Inputs, under build-out/:
#   secureboot/varanus-secureboot-*.noarch.rpm   tools/local-build secureboot
#   obs-kernel/kernel-cachyos-*.x86_64.rpm        see tests/kernel-cachyos/signing-check.sh
#   vm/tw-kvm.qcow2   download.opensuse.org/tumbleweed/appliances/
#                     openSUSE-Tumbleweed-Minimal-VM.x86_64-kvm-and-xen.qcow2 (btrfs,
#                     snapper, grub2-snapper-plugin; combustion, not cloud-init)
#   vm/ovmf/          see tests/kernel-cachyos/vm-boot-test.sh
# Usage: [LAYOUT=flat|submenu] [HELPER=<other varanus-secureboot rpm>] \
#          tests/boot-default/vm-snapshot-test.sh
# Logs: build-out/vm/default-snapshot-$LAYOUT/. Results: docs/research/boot-default.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

LAYOUT=${LAYOUT:-flat}
case $LAYOUT in flat | submenu) ;; *) echo "LAYOUT must be flat or submenu" >&2; exit 2 ;; esac
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
W=build-out/vm/default-snapshot-$LAYOUT PORT=${PORT:-2234} SB=0 SEED=combustion SIZE=24G
# shellcheck disable=SC2034
BASE=${BASE:-build-out/vm/tw-kvm.qcow2}
helper=${HELPER:-$(ls build-out/secureboot/varanus-secureboot-*.noarch.rpm)} || exit 1
kernel=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

STATE=/var/lib/varanus-secureboot/default-kernel
saved() { g "grub2-editenv list | sed -n 's/^saved_entry=//p'"; }
pref() { g "sed -n 's/^flavor=//p' $STATE"; }
idpath() {   # the id the unit should set for kernel release $1 (see vm-unit-test.sh)
  local uuid
  uuid=$(g "grep -m1 -o \"menuentry_id_option 'gnulinux-[^']*-advanced-[^']*'\" /boot/grub2/grub.cfg" |
    sed "s/.*-advanced-\\([^']*\\)'/\\1/")
  if [ "$LAYOUT" = flat ]; then echo "gnulinux-$1-advanced-$uuid"
  else echo "gnulinux-advanced-$uuid>gnulinux-$1-advanced-$uuid"; fi
}
settle() {
  for _ in $(seq 30); do
    g "systemctl is-active -q varanus-secureboot-default.service" || break; sleep 1
  done
  sleep 2
}
expect_default() {   # expect_default WHAT RELEASE
  [ "$(saved)" = "$(idpath "$2")" ] && ok "$1: saved_entry is $2" \
    || bad "$1: saved_entry '$(saved)', expected $2"
}
expect_boot() {   # expect_boot WHAT RELEASE
  [ "$(g uname -r)" = "$2" ] && ok "$1: booted $2" || bad "$1: booted $(g uname -r), expected $2"
}
expect_pref() {   # expect_pref WHAT FLAVOR
  [ "$(pref)" = "$2" ] && ok "$1: preference $2" || bad "$1: preference '$(pref)', expected $2"
}
journal() { g "journalctl -b -u varanus-secureboot-default.service -o cat -q --no-pager | grep '^default:'"; }
no_pick() {   # no_pick WHAT
  if grep -q 'picked from the boot menu' <<<"$(journal)"; then bad "$1: counted as a pick"
  else ok "$1: not counted as a pick"; fi
}
root_sub() { g "findmnt -no FSROOT /"; }
# Boots snapshot $1 once through GRUB's snapshot menu, as a user would pick it.
boot_snapshot() {
  local title
  title=$(g "sed -n 's/^ *menuentry  *\"\\([^\"]*\\)\".*/\\1/p' /.snapshots/$1/grub-snapshot.cfg")
  [ -n "$title" ] || { bad "no GRUB menu entry for snapshot $1"; exit 1; }
  g "grub2-reboot 'Start bootloader from a read-only snapshot>$title'"
  reboot_vm >/dev/null || exit 1
}

echo "== boot 1: Tumbleweed Minimal-VM (btrfs, snapper), Secure Boot off, LAYOUT=$LAYOUT"
wait_ssh || exit 1
g "rpm -q snapper grub2-snapper-plugin" >/dev/null && ok "snapper + grub2-snapper-plugin" \
  || { bad "image lacks snapper or grub2-snapper-plugin"; exit 1; }
g "sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' /etc/default/grub"
[ "$LAYOUT" = flat ] && g "echo GRUB_DISABLE_SUBMENU=y >> /etc/default/grub"
g "update-bootloader --refresh"
kd=$(g "ls /boot/vmlinuz-*-default | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
gput "$helper" "$kernel" || exit 1
# zypper exits non-zero: kernel-cachyos's own cert %post fails while root is locked.
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$helper") /root/$(basename "$kernel")" \
  >"$W/install.log" 2>&1
g "rpm -q varanus-secureboot kernel-cachyos" >/dev/null && ok "helper + kernel-cachyos installed" \
  || { bad "install"; tail -20 "$W/install.log"; exit 1; }
settle
kc=$(g "ls /boot/vmlinuz-*-cachyos | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
expect_default "preference cachyos" "$kc"
# Snapshot A: both kernels, its grubenv saving kernel-default as the default.
g "sed -i 's/^flavor=.*/flavor=default/' $STATE && varanus-secureboot default" >/dev/null
expect_default "preference default, before snapshot A" "$kd"
snap=$(g "snapper create -p -d 'varanus test: default kernel saved'")
g "test -f /.snapshots/$snap/grub-snapshot.cfg" && ok "snapshot A is #$snap, in the GRUB menu" \
  || { bad "snapshot $snap has no grub-snapshot.cfg"; exit 1; }
g "sed -i 's/^flavor=.*/flavor=cachyos/' $STATE && varanus-secureboot default" >/dev/null
expect_default "preference cachyos again" "$kc"
g "update-bootloader --refresh"   # the snapshot menu lists A

echo "== boot 2: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "saved default" "$kc"
no_pick "boot 2"
before=$(g "cat $STATE")

echo "== boot 3: snapshot A from the snapshot menu"
boot_snapshot "$snap"
expect_boot "snapshot A (its grubenv's default)" "$kd"
echo "  root: $(root_sub)"
journal | sed 's/^/    journal: /'
grep -q 'booted from a snapshot' <<<"$(journal)" && ok "unit recognized the snapshot boot" \
  || bad "unit didn't report a snapshot boot"
g "systemctl is-failed -q varanus-secureboot-default.service" \
  && bad "unit failed on the snapshot boot" || ok "unit didn't fail"
[ "$(g "cat $STATE")" = "$before" ] && ok "state file unchanged" || bad "state file changed: $(g "cat $STATE" | tr '\n' ' ')"

echo "== boot 4: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "after the snapshot boot" "$kc"
no_pick "boot 4"
expect_pref "boot 4" cachyos

echo "== boot 5: snapshot A, snapper rollback"
boot_snapshot "$snap"
expect_boot "snapshot A" "$kd"
g "snapper --no-dbus rollback -d 'varanus test rollback'" >"$W/rollback.log" 2>&1 \
  && ok "snapper rollback" || { bad "snapper rollback"; cat "$W/rollback.log"; exit 1; }

echo "== boot 6: the rolled-back root, no key press"
reboot_vm >/dev/null || exit 1
expect_boot "rolled-back root (A's grubenv)" "$kd"
echo "  root: $(root_sub)"
journal | sed 's/^/    journal: /'
no_pick "boot 6"
expect_pref "boot 6" cachyos
expect_default "boot 6" "$kc"

echo "== boot 7: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "after the rollback" "$kc"
no_pick "boot 7"

echo "== boot 8: kernel-default picked once from the boot menu"
g "grub2-reboot '$(idpath "$kd")'"
reboot_vm >/dev/null || exit 1
expect_boot "picked entry" "$kd"
journal | sed 's/^/    journal: /'
expect_pref "a real pick after the rollback" default
expect_default "boot 8" "$kd"

echo "fails: $fails (logs in $W)"
exit "$fails"
