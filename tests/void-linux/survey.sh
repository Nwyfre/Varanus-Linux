#!/bin/bash
# SPDX-License-Identifier: MIT
# Survey Void Linux's live repos as a possible Varanus base (docs/research/base-candidates.md).
# Run inside a Void container:
#   docker run --rm -v "$PWD/tests/void-linux:/t:ro" ghcr.io/void-linux/void-glibc-full \
#     sh -c 'xbps-install -Syu xbps >/dev/null 2>&1; xbps-install -Sy bash >/dev/null; bash /t/survey.sh'
set -u

xbps-install -Sy >/dev/null 2>&1
xbps-install -y void-repo-nonfree void-repo-multilib void-repo-multilib-nonfree >/dev/null 2>&1
xbps-install -S >/dev/null 2>&1

echo "== repos (package counts)"
xbps-query -L

echo "== versions"
for p in linux linux-mainline linux-lts mesa plasma-workspace kwin gamescope gamemode MangoHud \
         steam wine lutris pipewire flatpak elogind nvidia nvidia-dkms nvidia-open-dkms gcc glibc \
         python3 firefox ananicy-cpp scx-scheds zram-generator zramen calamares gamescope-session \
         xpadneo xone corectrl LACT openrgb snapper grub-btrfs firewalld sbctl mokutil \
         systemd systemd-boot ukify dkms; do
  printf '%-18s %s\n' "$p" "$(xbps-query -R -p pkgver "$p" 2>/dev/null || echo MISSING)"
done

echo "== kernel series"
xbps-query -Rs linux | awk '{print $2}' | grep -E '^linux[0-9]+\.[0-9]+-[0-9]' | sort -V

echo "== codec libraries libavcodec links"
xbps-query -R --property=shlib-requires libavcodec \
  | grep -E -i 'x264|x265|aom|dav1d|vpx|svt' | tr '\n' ' '; echo

echo "== kde-plasma meta: packages a dry-run install adds"
xbps-install -n kde-plasma 2>/dev/null | grep -c ' install '

echo "== removing a package another one needs"
timeout 120 xbps-install -y gamemode >/dev/null 2>&1
xbps-remove -y libgamemode
echo "exit=$?"
