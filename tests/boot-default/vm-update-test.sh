#!/bin/bash
# SPDX-License-Identifier: MIT
# Same-flavor kernel update: when a newer kernel of the preferred flavor arrives (zypper
# up), does `varanus-secureboot default` move GRUB's default to it, and does the next boot
# use it without counting as a manual pick? Secure Boot off (cert state isn't the point).
#   1. kernel-cachyos + kernel-default 7.3.5 (older, from the history repo) installed,
#      kernel-default 7.3.7 removed, preference set to default -> saved is 7.3.5
#   2. zypper up kernel-default (7.3.7 arrives next to 7.3.5)     -> saved is 7.3.7
#   3. reboot, no key press                                        -> boots 7.3.7, still default
# LAYOUT=flat (default, Varanus) or LAYOUT=submenu (stock Tumbleweed), as vm-unit-test.sh.
# Runs on the host (QEMU only). Inputs, under build-out/:
#   secureboot/varanus-secureboot-*.noarch.rpm   tools/local-build secureboot
#   obs-kernel/kernel-cachyos-*.x86_64.rpm        see tests/kernel-cachyos/signing-check.sh
#   history/kernel-default-7.3.5-1.1.x86_64.rpm   download.opensuse.org/history/20261125/
#                                                 tumbleweed/repo/oss/x86_64/
#   vm/tw-cloud.qcow2, vm/ovmf/                   see tests/kernel-cachyos/vm-boot-test.sh
# Usage: [LAYOUT=flat|submenu] tests/boot-default/vm-update-test.sh
# Logs: build-out/vm/default-update-$LAYOUT/. Results: docs/research/boot-default.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

LAYOUT=${LAYOUT:-flat}
case $LAYOUT in flat | submenu) ;; *) echo "LAYOUT must be flat or submenu" >&2; exit 2 ;; esac
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
W=build-out/vm/default-update-$LAYOUT PORT=${PORT:-2233} SB=0
helper=$(ls build-out/secureboot/varanus-secureboot-*.noarch.rpm) || exit 1
kernel=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
old=build-out/history/kernel-default-7.3.5-1.1.x86_64.rpm
[ -f "$old" ] || { echo "missing $old" >&2; exit 1; }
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
kernels() { g "ls /boot/vmlinuz-* | sed 's|/boot/vmlinuz-||' | sort -V | tr '\n' ' '"; }
journal() { g "journalctl -b -u varanus-secureboot-default.service -o cat -q --no-pager" | sed 's/^/    journal: /'; }

echo "== boot 1: stock Tumbleweed, Secure Boot off, LAYOUT=$LAYOUT"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
g "sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' /etc/default/grub"
[ "$LAYOUT" = flat ] && g "echo GRUB_DISABLE_SUBMENU=y >> /etc/default/grub"
g "update-bootloader --refresh"
new=$(g "ls /boot/vmlinuz-*-default | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
newpkg=$(g "rpm -qf /boot/vmlinuz-$new")
echo "  image kernel-default: $new ($newpkg)"
gput "$helper" "$kernel" "$old" || exit 1
# zypper exits non-zero: kernel-cachyos's own cert %post fails while root is locked.
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$helper") /root/$(basename "$kernel")" \
  >"$W/install.log" 2>&1
g "rpm -q varanus-secureboot kernel-cachyos" >/dev/null && ok "helper + kernel-cachyos installed" \
  || { bad "install"; tail -20 "$W/install.log"; exit 1; }
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$old")" >"$W/install-old.log" 2>&1
g "rpm -q kernel-default-7.3.5-1.1" >/dev/null && ok "kernel-default 7.3.5 installed next to $new" \
  || { bad "kernel-default 7.3.5 not installed"; tail -20 "$W/install-old.log"; exit 1; }
settle
kc=$(g "ls /boot/vmlinuz-*-cachyos | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
expect_default "preference cachyos" "$kc"

echo "== boot 2: kernel-cachyos (so kernel-default $new can be removed)"
reboot_vm >/dev/null || exit 1
expect_boot "saved default" "$kc"
g "zypper -n rm --no-clean-deps $newpkg" >"$W/rm-new.log" 2>&1
g "rpm -q $newpkg" >/dev/null && { bad "$newpkg still installed"; exit 1; } || ok "$newpkg removed"
settle
echo "  kernels: $(kernels)"
g "sed -i 's/^flavor=.*/flavor=default/' $STATE && varanus-secureboot default" | sed 's/^/    /'
old_rel=$(g "ls /boot/vmlinuz-*-default | sort -V | tail -1 | sed 's|/boot/vmlinuz-||'")
expect_default "preference default, only the old kernel-default" "$old_rel"

echo "== zypper up kernel-default (same-flavor update)"
g "zypper -n --gpg-auto-import-keys ref >/dev/null 2>&1; zypper -n up --no-recommends kernel-default" \
  >"$W/update.log" 2>&1
echo "  kernels: $(kernels)"
# The cloud image ships kernel-default-base; the update brings kernel-default, same release.
g "test -e /boot/vmlinuz-$new" && ok "$new installed by the update ($(g "rpm -qf /boot/vmlinuz-$new"))" \
  || { bad "update didn't install $new"; tail -20 "$W/update.log"; exit 1; }
settle; journal
expect_default "after the update" "$new"

echo "== boot 3: no key press"
reboot_vm >/dev/null || exit 1
expect_boot "updated kernel" "$new"
journal
[ "$(pref)" = default ] && ok "preference still default (not a manual pick)" || bad "preference: $(pref)"
expect_default "after boot 3" "$new"

echo "fails: $fails (logs in $W)"
exit "$fails"
