#!/bin/bash
# SPDX-License-Identifier: MIT
# Does zypper install the hardware Vulkan and VA-API drivers when
# solver.onlyRequires = true (Varanus's zypp drop-in)? libvulkan_radeon/_intel only have
# "Supplements: (kernel-default and namespace:modalias(pci:...))", Mesa-libva only
# "Supplements: Mesa". The container sees the host's /sys, so modalias matching fires for
# the host's GPU. steam needs the Non-OSS repo, which the stock image has enabled.
# Run: docker run --rm -v "$PWD/tests/gpu-drivers:/t:ro" -v "$PWD/settings:/s:ro" \
#        opensuse/tumbleweed bash /t/test.sh
# Results: docs/research/gpu-drivers.md
CONF=/usr/etc/zypp/zypp.conf.d
rm -f "$CONF/no-recommends.conf"   # the image's own; start from stock behaviour
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in gawk pciutils >/dev/null 2>&1
DRV='^(libvulkan_|Mesa-libva|Mesa-vulkan-anti-lag|Mesa-dri)'
# Packages in the "NEW package(s)" blocks of a dry run, filtered to GPU drivers.
newdrv() {
  "$@" 2>&1 | awk '/NEW package/{f=1;next} /^$/{f=0} f' | tr ' ' '\n' |
    grep -E "$DRV" | sort | tr '\n' ' '
}
show() { local r; r=$(newdrv "${@:2}"); echo "  [$1] -> ${r:-none}"; }
varanus_on()  { cp /s/50-varanus.conf "$CONF/50-varanus.conf"; }
varanus_off() { rm -f "$CONF/50-varanus.conf"; }

echo "== host GPUs seen in the container"
lspci -nn 2>/dev/null | grep -E 'VGA|3D|Display' | sed 's/^/  /'

echo "== no kernel installed"
varanus_off; show "recommends on:  in steam" zypper -n in -D steam
varanus_on;  show "onlyRequires:   in steam" zypper -n in -D steam
varanus_off; show "recommends on:  in kernel-default steam" zypper -n in -D kernel-default steam
varanus_on;  show "onlyRequires:   in kernel-default steam" zypper -n in -D kernel-default steam

echo "== kernel-default installed with onlyRequires (as on Varanus)"
varanus_on
zypper -n -q in kernel-default >/dev/null 2>&1
rpm -q kernel-default >/dev/null && echo "  installed: $(rpm -q kernel-default)" || echo "  kernel-default NOT installed"
echo "  drivers installed: $(rpm -qa | grep -E "$DRV" | sort | tr '\n' ' ')"
show "onlyRequires:   in steam" zypper -n in -D steam
show "onlyRequires:   inr" zypper -n inr -D
varanus_off
show "recommends on:  in steam" zypper -n in -D steam
show "recommends on:  inr" zypper -n inr -D
