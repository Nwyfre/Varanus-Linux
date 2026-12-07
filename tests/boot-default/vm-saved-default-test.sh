#!/bin/bash
# SPDX-License-Identifier: MIT
# Does `update-bootloader --default ENTRY` pick the boot kernel with GRUB_DEFAULT=saved, and
# which ENTRY form (id path or title path) survives grub2-mkconfig's grub2-check-default?
# Secure Boot off; kernel-cachyos installed, so it sorts first (entry 0). Booting
# kernel-default without a key press proves GRUB honored saved_entry.
# Runs on the host (QEMU only). Inputs: see tests/kernel-cachyos/vm-boot-test.sh header.
# Usage: tests/boot-default/vm-saved-default-test.sh
# Results: docs/research/boot-default.md
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
# shellcheck disable=SC2034  # W and SB are read by tests/lib/vm.sh
W=build-out/vm/saved-default PORT=${PORT:-2231} SB=0
rpm=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
gput "$rpm" || exit 1
g "zypper -n -q --no-gpg-checks in --no-recommends /root/$(basename "$rpm")" >/dev/null 2>&1
g "sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' /etc/default/grub && update-bootloader --refresh"
cfg=/boot/grub2/grub.cfg
uuid=$(g "sed -n \"s/.*'gnulinux-simple-\\([^']*\\)'.*/\\1/p\" $cfg")
kdef=$(g "ls /boot/vmlinuz-*-default | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
kc=$(g "ls /boot/vmlinuz-*-cachyos | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
sub_title=$(g "sed -n \"s/^submenu '\\([^']*\\)'.*/\\1/p\" $cfg")
def_title=$(g "sed -n \"s/^\\tmenuentry '\\([^']*with Linux $kdef\\)'.*/\\1/p\" $cfg")
id_path="gnulinux-advanced-$uuid>gnulinux-$kdef-advanced-$uuid"
title_path="$sub_title>$def_title"
echo "grub.cfg: entry 0 = $(g "grep -m1 '^menuentry' $cfg | cut -d\\' -f2")"
echo "kernel-default $kdef, kernel-cachyos $kc"
echo "id path:    $id_path"
echo "title path: $title_path"

saved() { g "grub2-editenv list | sed -n 's/^saved_entry=//p'"; }
# setdef NAME ENTRY: set the default, refresh grub.cfg (runs grub2-check-default), reboot.
setdef() {
  if [ -n "$2" ]; then g "update-bootloader --default '$2'" || echo "  [$1] update-bootloader failed"
  else g "grub2-editenv - unset saved_entry"; fi
  local before after; before=$(saved)
  g update-bootloader --refresh; after=$(saved)
  [ "$before" = "$after" ] || echo "  [$1] check-default rewrote saved_entry: '$before' -> '$after'"
  reboot_vm >/dev/null || { echo "  [$1] -> no boot"; return; }
  echo "[$1] saved_entry='$(saved)' -> booted $(g uname -r)"
}
setdef "no saved_entry"       ""
setdef "id path"              "$id_path"
setdef "title path"           "$title_path"
setdef "invalid entry"        "no-such-entry"

# Stale entries (kernel gone): what grub2-check-default does, without booting.
stale() {   # stale NAME ENTRY
  g "update-bootloader --default '$2'"; g update-bootloader --refresh
  echo "[stale $1] '$2' -> after refresh: '$(saved)'"
}
stale "id path"    "gnulinux-advanced-$uuid>gnulinux-0.0.1-1-default-advanced-$uuid"
stale "title path" "$sub_title>${def_title/$kdef/0.0.1-1-default}"
