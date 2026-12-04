#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-base (with varanus-settings) in a throwaway Tumbleweed container.
# Run from the repo root after tools/local-build settings and tools/local-build base:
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
  /rpms/base/varanus-base-*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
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
check "rpm -V clean" rpm -V varanus-base
exit $fail
