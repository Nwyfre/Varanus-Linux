#!/bin/bash
# SPDX-License-Identifier: MIT
# Does zypper still install hardware-supplemented packages (Supplements:
# namespace:modalias(...) and kernel: kernel-firmware-*, ucode-*, sof-firmware) when
# solver.onlyRequires = true (Varanus's zypp drop-in)? The container sees the host's
# /sys, so modalias matching fires for the host's hardware.
# Run: docker run --rm -v "$PWD/tests/firmware:/t:ro" -v "$PWD/settings:/s:ro" \
#        opensuse/tumbleweed bash /t/test.sh
# Results: docs/research/firmware.md
CONF=/usr/etc/zypp/zypp.conf.d
rm -f "$CONF/no-recommends.conf"   # the image's own; start from stock behaviour
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in gawk >/dev/null 2>&1
# Packages in the "NEW package(s)" blocks of a dry run, filtered to firmware/microcode.
newfw() {
  "$@" 2>&1 | awk '/NEW package/{f=1;next} /^$/{f=0} f' | tr ' ' '\n' |
    grep -E '^(kernel-firmware|ucode-|sof-firmware)' | sort | tr '\n' ' '
}
show() { local r; r=$(newfw "${@:2}"); echo "  [$1] -> ${r:-none}"; }
varanus_on()  { cp /s/50-varanus.conf "$CONF/50-varanus.conf"; }
varanus_off() { rm -f "$CONF/50-varanus.conf"; }

echo "== host hardware seen in the container"
grep -m1 '^vendor_id' /proc/cpuinfo | sed 's/^/  /'
[ -d /sys/bus/pci/devices ] && echo "  /sys/bus/pci visible: $(find /sys/bus/pci/devices -mindepth 1 -maxdepth 1 | wc -l) devices"

echo "== no kernel installed"
varanus_off; show "recommends on:  in kernel-default" zypper -n in -D kernel-default
varanus_on;  show "onlyRequires:   in kernel-default" zypper -n in -D kernel-default
varanus_on;  show "onlyRequires:   inr" zypper -n inr -D

echo "== kernel-default installed with onlyRequires (as on Varanus)"
varanus_on
zypper -n -q in kernel-default >/dev/null 2>&1
rpm -q kernel-default >/dev/null && echo "  installed: $(rpm -q kernel-default)" || echo "  kernel-default NOT installed"
echo "  firmware/microcode installed: $(rpm -qa 'kernel-firmware*' 'ucode-*' sof-firmware | sort | tr '\n' ' ')"
show "onlyRequires:   inr" zypper -n inr -D
show "onlyRequires:   in htop (unrelated)" zypper -n in -D htop
show "onlyRequires:   dup" zypper -n dup -D
varanus_off
show "recommends on:  inr" zypper -n inr -D
show "recommends on:  in htop (unrelated)" zypper -n in -D htop
