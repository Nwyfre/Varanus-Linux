#!/bin/bash
# SPDX-License-Identifier: MIT
# Test `varanus-secureboot default` (varanus-secureboot-default.service and the file
# triggers on /usr/lib/modules) in a Tumbleweed VM with Secure Boot on and root locked:
#   1. kernel-cachyos installed, cert not enrolled -> default is kernel-default, boots it
#   2. cert enrolled (helper + MokManager)          -> default returns to kernel-cachyos
#   3. kernel-default picked from the boot menu     -> preference switches, pick sticks
#   4. kernel-cachyos removed and reinstalled (sorts above kernel-default) -> stays default
# LAYOUT=flat (default; Varanus: GRUB_DISABLE_SUBMENU=y, every kernel top-level) or
# LAYOUT=submenu (stock Tumbleweed: kernels in the Advanced options submenu).
# Runs on the host (QEMU only). Inputs, under build-out/:
#   secureboot/varanus-secureboot-*.noarch.rpm   tools/local-build secureboot
#   obs-kernel/kernel-cachyos-*.x86_64.rpm        see tests/kernel-cachyos/signing-check.sh
#   vm/tw-cloud.qcow2, vm/ovmf/                   see tests/kernel-cachyos/vm-boot-test.sh
# Usage: [LAYOUT=flat|submenu] tests/boot-default/vm-unit-test.sh
# Logs and screenshots: build-out/vm/default-unit-$LAYOUT/. Results: docs/research/boot-default.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

# shellcheck disable=SC2034  # read by tests/lib/vm.sh
SB=1 MOKPW=varanus7   # one-time password; throwaway VM only
LAYOUT=${LAYOUT:-flat}
case $LAYOUT in flat | submenu) ;; *) echo "LAYOUT must be flat or submenu" >&2; exit 2 ;; esac
W=build-out/vm/default-unit-$LAYOUT PORT=${PORT:-2232}
helper=$(ls build-out/secureboot/varanus-secureboot-*.noarch.rpm) || exit 1
kernel=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

STATE=/var/lib/varanus-secureboot/default-kernel
saved() { g "grub2-editenv list | sed -n 's/^saved_entry=//p'"; }
pref() { g "sed -n 's/^flavor=//p' $STATE"; }
# The id the unit should have set for kernel release $1: the entry id (flat) or the
# id path "<submenu id>><entry id>" (submenu). Ids end in the root filesystem UUID.
idpath() {
  local uuid
  uuid=$(g "grep -m1 -o \"menuentry_id_option 'gnulinux-[^']*-advanced-[^']*'\" /boot/grub2/grub.cfg" |
    sed "s/.*-advanced-\\([^']*\\)'/\\1/")
  if [ "$LAYOUT" = flat ]; then echo "gnulinux-$1-advanced-$uuid"
  else echo "gnulinux-advanced-$uuid>gnulinux-$1-advanced-$uuid"; fi
}
# Wait for the --no-block service run started by a file trigger to finish.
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
  grep -qx success <<<"$(g "systemctl show -p Result --value varanus-secureboot-default.service")" \
    && ok "$1: default service ran at boot" || bad "$1: default service failed"
}
journal() { g "journalctl -b -u varanus-secureboot-default.service -o cat -q --no-pager" | sed 's/^/    journal: /'; }

echo "== boot 1: stock Tumbleweed, Secure Boot on, root locked"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
g "usermod -p '!*' root"
# As the Varanus image will: GRUB_DEFAULT=saved (and, for flat, GRUB_DISABLE_SUBMENU=y).
# A visible menu with time for key presses.
g "sed -i -e 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' -e 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=8/' \
   -e 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub"
[ "$LAYOUT" = flat ] && g "echo GRUB_DISABLE_SUBMENU=y >> /etc/default/grub"
g "update-bootloader --refresh"
kdef=$(g "ls /boot/vmlinuz-*-default | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
gput "$helper" "$kernel" || exit 1

echo "== install $(basename "$helper")"
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$helper")" >"$W/install-helper.log" 2>&1 \
  && ok "zypper install" || { bad "zypper install"; tail -20 "$W/install-helper.log"; }
[ "$(g systemctl is-enabled varanus-secureboot-default.service)" = enabled ] \
  && ok "default service enabled (preset)" || bad "default service not enabled"
settle; journal
expect_default "no kernel-cachyos yet" "$kdef"
[ "$(pref)" = cachyos ] && ok "preference: cachyos" || bad "preference: $(pref)"

echo "== install $(basename "$kernel") (cert can't be queued: root locked)"
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$kernel")" >"$W/install-kernel.log" 2>&1
kc=$(g "rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p'")
[ -n "$kc" ] && ok "kernel-cachyos $kc installed" || { bad "kernel-cachyos not installed"; exit 1; }
settle; journal
echo "  grub.cfg entry 0: $(g "grep -m1 '^menuentry' /boot/grub2/grub.cfg | cut -d\\' -f2")"
expect_default "cert not enrolled" "$kdef"

echo "== boot 2: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "unenrolled kernel-cachyos" "$kdef"
[ "$(pref)" = cachyos ] && ok "preference still cachyos (safety net isn't a pick)" || bad "preference: $(pref)"

echo "== enroll the cert, boot 3 through MokManager"
g "printf '%s\n%s\n' $MOKPW $MOKPW | varanus-secureboot" >"$W/enroll.log" 2>&1 || bad "helper exit $?"
reboot_vm mok >/dev/null || exit 1
expect_boot "after MokManager (default was still kernel-default)" "$kdef"
journal
expect_default "cert enrolled" "$kc"

echo "== boot 4: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "enrolled kernel-cachyos" "$kc"

echo "== boot 5: pick kernel-default from the boot menu"
n=$(firmware_starts); g systemctl reboot
timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
# The saved entry (kernel-cachyos) is highlighted; the kernels are listed as cachyos,
# cachyos recovery, default, ... (flat: in the top menu; submenu: GRUB highlights
# "Advanced options" itself, and the list is inside it).
sleep 4; shot menu
[ "$LAYOUT" = submenu ] && { keys ret; sleep 1; }
keys down down; shot pick; keys ret
wait_ssh >/dev/null || exit 1
expect_boot "manual pick" "$kdef"
journal
[ "$(pref)" = default ] && ok "preference switched to default" || bad "preference: $(pref)"
expect_default "after manual pick" "$kdef"

echo "== boot 6: no key press"
# Screenshot: kernel-default (not entry 0) should be highlighted (flat), or "Advanced options".
n=$(firmware_starts); g systemctl reboot
timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
sleep 4; shot menu-default
wait_ssh >/dev/null || exit 1
expect_boot "pick sticks" "$kdef"
[ "$(pref)" = default ] && ok "preference still default" || bad "preference: $(pref)"

echo "== remove and reinstall kernel-cachyos (it sorts above kernel-default)"
# zypper exits non-zero here: the kernel's own cert %postun fails while root is locked.
g "zypper -n rm kernel-cachyos" >"$W/rm-kernel.log" 2>&1
g "rpm -q kernel-cachyos" >/dev/null && bad "kernel-cachyos still installed" || ok "kernel-cachyos removed"
settle; expect_default "after removal" "$kdef"
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$kernel")" >"$W/reinstall-kernel.log" 2>&1
settle; expect_default "after reinstall" "$kdef"
g "varanus-secureboot status" | sed 's/^/    /'

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
