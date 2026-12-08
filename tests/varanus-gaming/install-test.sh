#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-gaming and the ananicy-cpp and lactd presets in a throwaway
# Tumbleweed container, in each install order rpm can produce. The stock image has
# Non-OSS enabled (steam, wine-mono). Run from the repo root after tools/local-build
# for settings, secureboot, base, gaming, bottles, ananicy-cpp, ananicy-rules-cachyos and
# game-devices-udev:
#   for o in together ananicy-first settings-first; do
#     docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-gaming:/t:ro" \
#       opensuse/tumbleweed bash /t/install-test.sh "$o"; done
set -uo pipefail
order=${1:?usage: install-test.sh together|ananicy-first|settings-first}
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: [$order] $d"; else echo "FAIL: [$order] $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
inst() { zypper -n -q --no-gpg-checks in "$@" >/dev/null || { echo "FAIL: [$order] install $*"; exit 1; }; }

# [0-9]* skips the -debuginfo/-debugsource RPMs a --debug build leaves next to it.
# Built in :Gaming. The *-first orders install these before our settings package.
ananicy=(/rpms/ananicy-cpp/ananicy-cpp-[0-9]*.x86_64.rpm
         /rpms/ananicy-rules-cachyos/ananicy-rules-cachyos-[0-9]*.noarch.rpm
         /rpms/bottles/Bottles-[0-9]*.noarch.rpm
         /rpms/game-devices-udev/game-devices-udev-[0-9]*.noarch.rpm)
ours=(/rpms/settings/varanus-settings-[0-9]*.noarch.rpm
      /rpms/secureboot/varanus-secureboot-[0-9]*.noarch.rpm
      /rpms/base/varanus-base-[0-9]*.noarch.rpm)
gaming=(/rpms/gaming/varanus-gaming-[0-9]*.noarch.rpm)

zypper -n -q ref >/dev/null
case "$order" in
  together)       inst "${ours[@]}" "${gaming[@]}" "${ananicy[@]}" ;;  # what the installer does
  # lact comes from Tumbleweed; installing it first is the order the trigger exists for.
  ananicy-first)  inst "${ananicy[@]}" lact; inst "${ours[@]}" "${gaming[@]}" ;;
  settings-first) inst "${ours[@]}"; inst "${gaming[@]}" "${ananicy[@]}" ;;
  *)              echo "unknown order $order" >&2; exit 2 ;;
esac
echo "PASS: [$order] installed $(rpm -q varanus-gaming ananicy-cpp | tr '\n' ' ')"

check "preset: enable ananicy-cpp.service" \
  grep -qx 'enable ananicy-cpp.service' /usr/lib/systemd/system-preset/80-varanus.preset
check "ananicy-cpp.service enabled" quiet systemctl is-enabled ananicy-cpp.service
check "scx.service still enabled" quiet systemctl is-enabled scx.service
check "preset: enable lactd.service" \
  grep -qx 'enable lactd.service' /usr/lib/systemd/system-preset/80-varanus.preset
check "lactd.service enabled" quiet systemctl is-enabled lactd.service
for p in Bottles steam wine-staging wine-staging-32bit wine-gecko wine-mono lutris ProtonPlus \
         gamescope mangohud-32bit lact Mesa-libGL1-32bit libpulse0-32bit \
         steam-devices game-devices-udev; do
  check "installed: $p" quiet rpm -q "$p"
done
check "no unsatisfied dependencies (rpm -Va)" quiet bash -c '! rpm -Va --nofiles --nodigest --nosignature 2>&1 | grep -q "Unsatisfied"'
exit $fail
