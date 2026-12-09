#!/bin/bash
# SPDX-License-Identifier: MIT
# Test varanus-settings' writeback tuning in a Tumbleweed VM (QEMU/KVM) with a USB stick,
# a SATA HDD, a SATA SSD, an NVMe disk and an SD card: the dirty ratios, and the per-device caps
# from 61-varanus-writeback.rules after install, after a reboot, and for a USB stick
# plugged in later.
# Runs on the host (QEMU only). Inputs, under build-out/:
#   settings/varanus-settings-*.noarch.rpm   tools/local-build settings
#   vm/tw-cloud.qcow2, vm/ovmf/              see tests/kernel-cachyos/vm-boot-test.sh
# Usage: [MEM=1G] tests/varanus-settings/vm-writeback-test.sh
# Logs: build-out/vm/writeback-$MEM/. Results: docs/research/writeback.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

SB=0 PORT=${PORT:-2240} MEM=${MEM:-4G}
export SB MEM
W=build-out/vm/writeback-$MEM
D=build-out/vm/writeback-disks
rpm=$(ls build-out/settings/varanus-settings-*.noarch.rpm) || exit 1
mkdir -p "$D"
for d in usb usb2 hdd ssd nvme sd; do qemu-img create -q -f raw "$D/$d.img" 1G; done
EXTRA="-device qemu-xhci,id=xhci
 -drive if=none,id=usb,format=raw,file=$D/usb.img -device usb-storage,bus=xhci.0,drive=usb,serial=VARUSB
 -device ahci,id=sata
 -drive if=none,id=hdd,format=raw,file=$D/hdd.img -device ide-hd,bus=sata.0,drive=hdd,rotation_rate=7200,serial=VARHDD
 -drive if=none,id=ssd,format=raw,file=$D/ssd.img -device ide-hd,bus=sata.1,drive=ssd,rotation_rate=1,serial=VARSSD
 -drive if=none,id=nvme,format=raw,file=$D/nvme.img -device nvme,drive=nvme,serial=VARNVME
 -device sdhci-pci,id=sdhci
 -drive if=none,id=sd,format=raw,file=$D/sd.img -device sd-card,drive=sd"
EXTRA=$(echo "$EXTRA" | tr '\n' ' ')
export EXTRA
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

# The SD card has no serial; it is the only mmcblk device.
dev() {
  if [ "$1" = SD ]; then g "lsblk -dno NAME | grep '^mmcblk'"; return; fi
  g "lsblk -dno NAME,SERIAL | awk '\$2==\"$1\" {print \$1}'"
}
bdi() { g "cat /sys/block/$1/bdi/$2"; }
MiB=1048576
thresh() { echo $(($(g "awk '/^nr_dirty_threshold/ {print \$2}' /proc/vmstat") * 4096)); }
# cap <serial> <MiB or 0 for none>: strict_limit and max_bytes within 25 % of the target.
# The kernel stores max_bytes as a share of the global dirty limit, which moves with
# free memory, and converts back on read; with 1 GB RAM it drifted by 11 %.
# A target above the global dirty limit is rejected (EINVAL); the limit applies instead.
cap() {
  local d s m want=$(($2 * MiB)) t
  d=$(dev "$1"); [ -n "$d" ] || { echo "  SKIP $1: no such disk in this kernel"; return; }
  s=$(bdi "$d" strict_limit); m=$(bdi "$d" max_bytes); t=$(thresh)
  local info="$1 ($d): strict_limit=$s max_bytes=$m ($((m / MiB)) MiB)"
  [ "$want" -gt "$t" ] && { want=$t; info="$info, cap above the dirty limit"; }
  if [ "$2" = 0 ]; then
    [ "$s" = 0 ] && ok "$info, no cap" || bad "$info, expected no cap"
  else
    [ "$s" = 1 ] && [ "$m" -gt $((want * 3 / 4)) ] && [ "$m" -lt $((want * 5 / 4)) ] &&
      ok "$info" || bad "$info, expected strict_limit=1, about $2 MiB"
  fi
}
caps() {
  cap VARUSB 16; cap VARHDD 256; cap SD 256; cap VARSSD 0; cap VARNVME 0
  echo "  dirty threshold: $(($(thresh) / MiB)) MiB"
}
ratios() {
  local r b
  r=$(g sysctl -n vm.dirty_ratio); b=$(g sysctl -n vm.dirty_background_ratio)
  [ "$r/$b" = "$1" ] && ok "dirty_ratio/dirty_background_ratio = $r/$b" || bad "ratios $r/$b, expected $1"
}

echo "== boot 1: stock Tumbleweed, $MEM RAM"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
# The cloud image boots kernel-default-base, which has no SD/MMC drivers. Installing
# varanus-settings pulls in a full kernel (kmod(ntsync.ko)), so the SD card appears after
# the reboot; until then its checks are skipped.
for s in VARUSB VARHDD SD VARSSD VARNVME; do
  d=$(dev $s); [ -n "$d" ] || { echo "  $s: not present"; continue; }
  echo "  $s=$d rotational=$(g "cat /sys/block/$d/queue/rotational") removable=$(g "cat /sys/block/$d/removable")" \
    "$(g "udevadm info -q property -n $d | grep ^ID_BUS=")"
done
ratios 20/10
cap VARUSB 0; cap VARHDD 0

echo "== install varanus-settings, apply without reboot"
gput "$rpm"
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$rpm")" >"$W/install.log" 2>&1 &&
  ok "zypper install" || { bad "zypper install"; tail -20 "$W/install.log"; }
g "sysctl -q --system; udevadm trigger --action=change --subsystem-match=block; udevadm settle"
ratios 10/3
caps

echo "== boot 2: after a reboot"
reboot_vm || exit 1
ratios 10/3
caps
echo "  udev messages about bdi: $(g "journalctl -b -q -u systemd-udevd | grep -ci bdi")"
[ "$(g "cat /sys/block/sr0/bdi/strict_limit")" = 0 ] && ok "sr0 (cloud-init CD) not capped" || bad "sr0 capped"
g "journalctl -b -q -u systemd-udevd | grep -i bdi | head -5"

echo "== USB stick plugged in after boot"
mon "drive_add 0 if=none,id=usb2,format=raw,file=$(realpath "$D/usb2.img")"
mon "device_add usb-storage,bus=xhci.0,drive=usb2,serial=VARUSB2"
for _ in $(seq 20); do [ -n "$(dev VARUSB2)" ] && break; sleep 1; done
g "udevadm settle"
cap VARUSB2 16

echo "== $fails failure(s)"
exit $((fails > 0))
