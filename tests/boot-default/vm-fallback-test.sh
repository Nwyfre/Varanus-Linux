#!/bin/bash
# SPDX-License-Identifier: MIT
# Does GRUB's `fallback` rescue an unenrolled kernel-cachyos under Secure Boot?
# Secure Boot VM with root locked (so the kernel's %post queues no cert), kernel-cachyos
# installed, then grub.cfg gets `set fallback=<value>` pointing at kernel-default, and the
# VM reboots unattended. Expected per GRUB 2.16 menu.c: only numbers work, so both
# variants end at "Failed to boot both default and fallback entries" (screenshots).
# Runs on the host (QEMU only). Inputs: see tests/kernel-cachyos/vm-boot-test.sh header.
# Usage: tests/boot-default/vm-fallback-test.sh
# Screenshots: build-out/vm/fallback/{path,id}-*.png. Results: docs/research/boot-default.md
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
W=build-out/vm/fallback PORT=${PORT:-2230}
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
SB=1
rpm=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
echo "GRUB_DEFAULT: $(g "sed -n 's/^GRUB_DEFAULT=//p' /etc/default/grub")"
gput "$rpm" || exit 1
g "zypper -n -q --no-gpg-checks in --no-recommends /root/$(basename "$rpm")" >/dev/null 2>&1
g "cp /boot/grub2/grub.cfg /root/grub.cfg.orig"
uuid=$(g "sed -n \"s/.*'gnulinux-simple-\\([^']*\\)'.*/\\1/p\" /boot/grub2/grub.cfg")
kdef=$(g "ls /boot/vmlinuz-*-default | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
echo "kernel-default $kdef, root uuid $uuid"

# Boots kernel-default by hand: menu > Advanced options > third entry (after cachyos + recovery).
# By then GRUB is back at its menu (no countdown); `ret` there would boot cachyos again.
manual_default() {
  sleep 5; keys down ret; sleep 2; keys down down ret; wait_ssh
}
try() {   # try NAME GRUB-SCRIPT-TO-APPEND
  local n i
  g "cp /root/grub.cfg.orig /boot/grub2/grub.cfg; cat >> /boot/grub2/grub.cfg" <<<"$2"
  n=$(firmware_starts); g systemctl reboot
  timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
  for i in 1 2 3 4 5 6 7 8 9 10; do sleep 2; shot "$1-$i"; done
  magick "$W/$1-10.ppm" "$W/$1-10.png"
  if g true 2>/dev/null; then echo "$1: booted $(g uname -r)"
  else echo "$1: no boot after 20 s (see $W/$1-10.png)"; manual_default || exit 1; fi
}
# 1. Submenu path, the syntax `default` accepts.
try path "set fallback=\"gnulinux-advanced-$uuid>gnulinux-$kdef-advanced-$uuid\""
# 2. A top-level copy of the kernel-default entry, referenced by id.
entry=$(g "awk '/menuentry .*$kdef. /{p=1} p{print} p&&/^\t}/{exit}' /root/grub.cfg.orig" \
  | sed -e 's/^\t//' -e "s/\$menuentry_id_option 'gnulinux-[^']*'/--id varanus-fallback/")
try id "$entry
set fallback=varanus-fallback"
