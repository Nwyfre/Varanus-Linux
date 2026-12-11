#!/bin/bash
# SPDX-License-Identifier: MIT
# What btrfsmaintenance runs by default on Tumbleweed: sysconfig defaults, timer
# schedules and preset state. See docs/research/btrfsmaintenance.md.
# Run: docker run --rm -v "$PWD/tests/btrfsmaintenance:/t:ro" opensuse/tumbleweed bash /t/test.sh
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in btrfsmaintenance >/dev/null 2>&1 || { echo "install failed"; exit 1; }
echo "[version] -> $(rpm -q btrfsmaintenance)"

cfg=/etc/sysconfig/btrfsmaintenance
[ -f "$cfg" ] || cfg=/usr/etc/sysconfig/btrfsmaintenance
echo "[config file] -> $cfg"
grep -E '^BTRFS_[A-Z_]+=' "$cfg" | grep -E 'PERIOD|MOUNTPOINTS|PATHS|USAGE|PRIORITY|ALLOW_CONCURRENCY|LOG|BATTERY' |
  sed 's/^/  /'

echo "[units shipped]"
rpm -ql btrfsmaintenance | grep -E '\.(timer|service|path)$' | sed 's/^/  /'

echo "[timer settings: OnCalendar, Persistent, RandomizedDelaySec]"
for t in $(rpm -ql btrfsmaintenance | grep -E '\.timer$'); do
  printf '  %s: %s\n' "${t##*/}" "$(grep -hE '^(OnCalendar|Persistent|RandomizedDelaySec|AccuracySec)' "$t" | tr '\n' ' ')"
done

echo "[preset rules mentioning btrfs]"
grep -rh btrfs /usr/lib/systemd/system-preset/ 2>/dev/null | sed 's/^/  /'

echo "[is-enabled after install (offline systemctl)]"
for f in $(rpm -ql btrfsmaintenance | grep -E '\.(timer|service|path)$'); do
  u=${f##*/}
  printf '  %s -> %s\n' "$u" "$(systemctl is-enabled "$u" 2>&1)"
done

echo "[refresh script: what it does with the PERIOD values]"
refresh=$(rpm -ql btrfsmaintenance | grep -E 'btrfsmaintenance-refresh-cron\.sh$')
grep -nE 'timer|OnCalendar|systemctl' "$refresh" | head -20 | sed 's/^/  /'

echo "[rpm scriptlets]"
rpm -q --scripts btrfsmaintenance | sed 's/^/  /'

echo "[drop-ins written by install]"
ls -d /etc/systemd/system/btrfs-*.timer.d 2>/dev/null | sed 's/^/  /' || true
cat /etc/systemd/system/btrfs-*.timer.d/*.conf 2>/dev/null | sed 's/^/  /'
echo "[enable symlinks]"
find /etc/systemd/system -name 'btrfs*' -type l 2>/dev/null | sed 's/^/  /'

echo "[service priority settings]"
grep -hE '^(Nice|IOSchedulingClass|IOSchedulingPriority|CPUSchedulingPolicy|ExecStart)' \
  /usr/lib/systemd/system/btrfs-balance.service /usr/lib/systemd/system/btrfs-scrub.service | sed 's/^/  /'
