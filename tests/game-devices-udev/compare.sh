#!/bin/bash
# SPDX-License-Identifier: MIT
# Which devices game-devices-udev grants uaccess to beyond Tumbleweed's steam-devices,
# and the reverse. Runs on the host: git + python3, plus tools/tw for the RPM.
#   tests/game-devices-udev/compare.sh [gdu-ref]      (default: tag 1.1)
# Results: docs/research/game-devices-udev.md
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(git -C "$here" rev-parse --show-toplevel)
ref=${1:-1.1}
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
mkdir -p "$w/steam-devices" "$w/gdu"
# shellcheck disable=SC2016  # expanded inside the container
"$repo/tools/tw" bash -c '
  set -euo pipefail
  zypper -n -q --gpg-auto-import-keys ref >/dev/null
  zypper -n -q --pkg-cache-dir /tmp/c download steam-devices >/dev/null
  r=$(find /tmp/c -name "steam-devices-*.rpm"); rpm -qp "$r" >&2
  cd /tmp && rpm2cpio "$r" | cpio -id --quiet "./usr/lib/udev/rules.d/*"
  tar -C /tmp/usr/lib/udev/rules.d -c .' | tar -C "$w/steam-devices" -x
# 51-these-are-not-joysticks-rm.rules only removes joystick classification; compare the
# access rules.
rm -f "$w/steam-devices/51-these-are-not-joysticks-rm.rules"
git clone -q --depth 1 --branch "$ref" https://codeberg.org/fabiscafe/game-devices-udev.git "$w/gdu" 2>/dev/null \
  || { git clone -q https://codeberg.org/fabiscafe/game-devices-udev.git "$w/gdu"; git -C "$w/gdu" checkout -q "$ref"; }
echo "game-devices-udev $(git -C "$w/gdu" describe --tags --always)" >&2
cd "$w" && python3 -I "$here/compare.py" steam-devices gdu/src
