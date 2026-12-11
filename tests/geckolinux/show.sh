#!/bin/bash
# SPDX-License-Identifier: MIT
# Show the GeckoLinux Rolling build inputs that docs/research/geckolinux.md relies on.
# Run: bash tests/geckolinux/show.sh   (downloads ~23 MB into a temp dir; reads only)
set -uo pipefail
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
base=https://raw.githubusercontent.com/geckolinux/geckolinux-project/geckolinux-release
ed=GeckoLinux_ROLLING_Plasma
curl -sSfL "$base/$ed.tar.gz" | tar xz -C "$tmp" --exclude='*.rpm' --exclude='*.svg*' --exclude='*.png' ||
  { echo "download failed"; exit 1; }
d=$tmp/$ed

echo "[zypp.conf settings] -> $(grep -vE '^\s*(#|$)' "$d/root/etc/zypp/zypp.conf" | tr '\n' ' ')"
echo "[patternType in config.xml (plusRecommended would install Recommends)] -> $(grep -c patternType "$d/config.xml")"
echo "[packages listed] -> $(grep -oP '(?<=<package name=")[^"-][^"]*' "$d/config.xml" | sort -u | wc -l)"
echo "[pattern packages listed] -> $(grep -oP '(?<=<package name=")patterns-[^"]+' "$d/config.xml" | sort -u | tr '\n' ' ')"
echo "[pattern removal in config.sh or Calamares] -> $(grep -rlE 'rm[^|]*patterns|-t pattern' "$d/config.sh" "$d/root/etc/calamares" 2>/dev/null | wc -l) files"
echo "[Calamares packages.conf operations]"
grep -vE '^\s*(#|$)' "$d/root/etc/calamares/modules/packages.conf" | sed 's/^/  /'
