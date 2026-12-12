#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-base (with varanus-settings) in a throwaway Tumbleweed container.
# Run from the repo root after tools/local-build settings, secureboot and base:
#   docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-base:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# The image already sets solver.onlyRequires (no-recommends.conf), as Varanus does.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
installed() { rpm -q "$1" >/dev/null; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null; }

zypper -n -q ref >/dev/null
# Control: what onlyRequires gives you from wireplumber alone (dry run).
plan=$(zypper -n in -D wireplumber 2>&1)
check "control: wireplumber alone does not pull pipewire-pulseaudio" not grep -qw pipewire-pulseaudio <<<"$plan"

zypper -n -q --no-gpg-checks in -y /rpms/settings/varanus-settings-*.noarch.rpm \
  /rpms/secureboot/varanus-secureboot-*.noarch.rpm /rpms/base/varanus-base-*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-base varanus-settings | tr '\n' ' ')"

for p in pipewire wireplumber pipewire-pulseaudio pipewire-alsa rtkit \
         gamemode gamemoded libgamemodeauto0 libgamemodeauto0-32bit libgamemode0-32bit; do
  check "$p installed" installed "$p"
done
check "gamemode group exists (gamemoded sysusers)" quiet getent group gamemode
check "scx installed" installed scx
# One transaction installs scx, varanus-settings' preset and its trigger together
# (docs/research/sched-ext.md); systemctl works offline here.
check "scx.service enabled by 80-varanus.preset" quiet systemctl is-enabled scx.service
# Firmware (docs/decisions.md "Firmware"): the desktop set, not the server NIC firmware.
for p in kernel-firmware-amdgpu kernel-firmware-i915 kernel-firmware-nvidia \
         kernel-firmware-iwlwifi kernel-firmware-bluetooth sof-firmware ucode-amd ucode-intel; do
  check "$p installed" installed "$p"
done
check "kernel-firmware-mellanox not installed" not installed kernel-firmware-mellanox
check "kernel-firmware-all not installed" not installed kernel-firmware-all
# Every kernel-firmware-* subpackage Tumbleweed has is either required or excluded on
# purpose: a new or renamed subpackage shows up here.
server="bnx2 chelsio dpaa2 liquidio mellanox nfp prestera qlogic"
new=$(zypper -n -q se -t package 'kernel-firmware-*' | awk -F'|' 'NR>2{gsub(/ /,"",$2); print $2}' |
  while read -r p; do
    f=${p#kernel-firmware-}
    [ "$p" = kernel-firmware-all ] && continue
    grep -qw "$f" <<<"$server" && continue
    rpm -q "$p" >/dev/null || echo "$p"
  done)
check "no kernel-firmware subpackage left out by accident${new:+: $new}" test -z "$new"
# GPU drivers (docs/decisions.md "GPU drivers"): this container has no kernel, so no
# Supplements can fire; everything below comes from varanus-base's Requires.
for p in libvulkan_radeon libvulkan_intel libvulkan_nouveau Mesa-vulkan-anti-lag \
         Mesa-libva intel-media-driver libinput-udev; do
  check "$p installed" installed "$p"
done
# btrfsmaintenance comes in the same transaction as varanus-settings; the settings
# trigger re-applies the preset (docs/research/btrfsmaintenance.md).
for t in btrfs-trim btrfs-defrag; do
  check "$t.timer disabled by 80-varanus.preset" not quiet systemctl is-enabled "$t.timer"
done
for t in btrfs-balance btrfs-scrub; do
  check "$t.timer enabled" quiet systemctl is-enabled "$t.timer"
done
# Conditional Requires "(X if Y)" (docs/research/recommends-drift.md): X arrives with Y.
check "man-pages-posix installed (with man-pages)" installed man-pages-posix
for p in qt6-translations qtkeychain-qt6-lang; do
  check "$p not installed without its Qt library" not installed "$p"
done
zypper -n -q in -y libQt6Core6 libqt6keychain1 >/dev/null || { echo "FAIL: install Qt libraries"; fail=1; }
# Translations without locale() provides (docs/research/lang-onlyrequires.md).
for p in qt6-translations qtkeychain-qt6-lang; do
  check "$p installed with its Qt library" installed "$p"
done
check "rpm -V clean" rpm -V varanus-base
exit $fail
