#!/bin/bash
# SPDX-License-Identifier: MIT
# How zram-generator and the kernel's swap defaults behave on stock Tumbleweed.
#   docker run --rm -v "$PWD/tests/zram:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Results: docs/research/zram.md
# The generator runs against a fake root (ZRAM_GENERATOR_ROOT), so no systemd boot or
# zram device is needed; it only writes the units it would create. Device setup
# (size, algorithm) ignores that root and needs a real zram device, so it isn't tested.
set -uo pipefail
zypper -n -q ref >/dev/null
zypper -n -q in -y zram-generator binutils cpio findutils >/dev/null 2>&1
echo "== versions"; rpm -q zram-generator
gen=/usr/lib/systemd/system-generators/zram-generator

echo "== config search paths compiled into the generator (man pages aren't installed)"
strings "$gen" | grep -o -E 'usr/local/libetcrun|usr/lib|systemd/zram-generator\.conf(\.d)?' | sort -u

# Fake root with 16 GiB RAM.
fake() {
    local root; root=$(mktemp -d)
    mkdir -p "$root/proc" "$root/usr/lib/systemd/zram-generator.conf.d" \
             "$root/etc/systemd/zram-generator.conf.d"
    printf 'MemTotal:       16777216 kB\n' > "$root/proc/meminfo"
    echo "$root"
}
run() { # $1 = case name, $2 = fake root
    local out; out=$(mktemp -d)
    if ZRAM_GENERATOR_ROOT="$2" "$gen" "$out" >/dev/null 2>&1; then
        local swap="$out/dev-zram0.swap"
        if [[ -f $swap ]]; then
            echo "[$1] -> dev-zram0.swap, $(grep -h -E '^(Priority|Options)=' "$swap" | tr '\n' ' ')"
        else
            echo "[$1] -> no swap unit"
        fi
    else
        echo "[$1] -> generator failed"
    fi
}
varanus='[zram0]
zram-size = ram
compression-algorithm = zstd
swap-priority = 100'

r=$(fake); run "no config (stock)" "$r"

r=$(fake); echo "$varanus" > "$r/usr/lib/systemd/zram-generator.conf.d/60-varanus-zram.conf"
run "vendor drop-in /usr/lib/systemd/zram-generator.conf.d/60-varanus-zram.conf" "$r"

r=$(fake); echo "$varanus" > "$r/usr/lib/systemd/zram-generator.conf.d/60-varanus-zram.conf"
: > "$r/etc/systemd/zram-generator.conf.d/60-varanus-zram.conf"
run "vendor drop-in + empty same-name file in /etc (mask)" "$r"

echo "== sysctl keys of interest (none = kernel default)"
grep -rn -E 'swappiness|page-cluster|watermark_|vfs_cache' /usr/lib/sysctl.d/ /etc/sysctl.d/ 2>/dev/null || echo none

echo "== kernel-default: zswap and zram config"
d=$(mktemp -d); zypper -n -q --pkg-cache-dir "$d" download kernel-default >/dev/null
k=$(find "$d" -name 'kernel-default-*.rpm' | head -1); basename "$k"
mkdir -p /x && cd /x && rpm2cpio "$k" | cpio -idm --quiet 2>/dev/null
grep -h -E 'CONFIG_ZSWAP(_DEFAULT_ON|_COMPRESSOR_DEFAULT)?[= ]|CONFIG_ZRAM(_DEF_COMP|_BACKEND_ZSTD|_BACKEND_LZ4)?=' /x/usr/lib/modules/*/config
