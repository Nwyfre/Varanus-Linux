#!/bin/bash
# SPDX-License-Identifier: MIT
# Show what stock Tumbleweed already sets for the items in docs/system-config.md.
#   docker run --rm -v "$PWD/tests/tw-defaults:/t:ro" opensuse/tumbleweed bash /t/survey.sh
# Results: docs/research/tw-defaults.md
set -uo pipefail
zypper -n -q ref >/dev/null
zypper -n -q in -y systemd udev libzypp zram-generator cpio zstd kmod findutils >/dev/null 2>&1
echo "== versions"; rpm -q systemd udev libzypp suse-module-tools zram-generator aaa_base
echo "== sysctl keys of interest (none = kernel default)"
grep -rn -E 'max_map_count|split_lock|dirty_|swappiness|page-cluster|vfs_cache' /usr/lib/sysctl.d/ /etc/sysctl.d/ 2>/dev/null || echo none
echo "== active (uncommented) I/O scheduler assignments"
grep -hn '^[^#]*queue/scheduler}="' /usr/lib/udev/rules.d/*.rules
echo "== systemd default limits (commented = compiled-in default)"
grep -h -E 'DefaultLimit(NOFILE|MEMLOCK)' /usr/lib/systemd/system.conf /usr/lib/systemd/system.conf.d/*.conf 2>/dev/null
echo "== zram-generator vendor config"; ls /usr/lib/systemd/zram-generator.conf 2>/dev/null || echo none
echo "== zypp.conf.d drop-ins and owners"
for f in /usr/etc/zypp/zypp.conf.d/*.conf; do echo "$f ($(rpm -qf "$f"))"; grep -v '^#' "$f"; done
echo "== kernel-default config + ntsync module"
d=$(mktemp -d); zypper -n -q --pkg-cache-dir "$d" download kernel-default >/dev/null
r=$(find "$d" -name 'kernel-default-*.rpm' | head -1); basename "$r"
mkdir -p /x && cd /x && rpm2cpio "$r" | cpio -idm --quiet 2>/dev/null
grep -h -E 'CONFIG_(NTSYNC|IOSCHED_BFQ|MQ_IOSCHED_DEADLINE|MQ_IOSCHED_KYBER|SCHED_CLASS_EXT|ZRAM)=' /x/usr/lib/modules/*/config
k=$(find /x -name 'ntsync.ko*' | head -1)
zstd -dqf "$k" -o /tmp/ntsync.ko && { echo "ntsync aliases:"; modinfo -F alias /tmp/ntsync.ko | grep . || echo "(none)"; }
