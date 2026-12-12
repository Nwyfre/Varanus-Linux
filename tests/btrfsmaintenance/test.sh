#!/bin/bash
# SPDX-License-Identifier: MIT
# What btrfsmaintenance runs by default on Tumbleweed: sysconfig defaults, timer
# schedules and preset state. See docs/research/btrfsmaintenance.md.
# Run: docker run --rm -v "$PWD/tests/btrfsmaintenance:/t:ro" opensuse/tumbleweed bash /t/test.sh
zypper -n -q refresh >/dev/null 2>&1
# systemd first, as on an installed system: btrfsmaintenance's %post enables timers with
# systemctl and presets its units, which both do nothing when systemd is missing.
# The image sets solver.onlyRequires, as Varanus does, so this is the presets package
# systemd itself requires.
zypper -n -q in systemd util-linux-systemd >/dev/null 2>&1 || { echo "systemd install failed"; exit 1; }
echo "[presets installed with systemd] -> $(rpm -qa 'systemd-presets*' | tr '\n' ' ')"
zypper -n -q in btrfsmaintenance 2>&1 | grep -vE '^$' | sed 's/^/  install: /' | tail -5
rpm -q btrfsmaintenance >/dev/null || { echo "install failed"; exit 1; }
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

echo "[rpm scriptlets: how %post calls the refresh script]"
rpm -q --scripts btrfsmaintenance | grep -n 'refresh-cron' | sed 's/^/  /'
echo "[BTRFS_TIMER_IMPLEMENTATION in the sysconfig] -> $(grep -c '^BTRFS_TIMER_IMPLEMENTATION=' "$cfg")"
echo "[cron links written by %post]"
find /etc/cron.* -name 'btrfs*' 2>/dev/null | sed 's/^/  /'

echo "[drop-ins written by install]"
find /etc/systemd/system -maxdepth 1 -name 'btrfs-*.timer.d' 2>/dev/null | sed 's/^/  /'
cat /etc/systemd/system/btrfs-*.timer.d/*.conf 2>/dev/null | sed 's/^/  /'
echo "[enable symlinks]"
find /etc/systemd/system -name 'btrfs*' -type l 2>/dev/null | sed 's/^/  /'

echo "[service priority settings]"
grep -hE '^(Nice|IOSchedulingClass|IOSchedulingPriority|CPUSchedulingPolicy|ExecStart)' \
  /usr/lib/systemd/system/btrfs-balance.service /usr/lib/systemd/system/btrfs-scrub.service | sed 's/^/  /'

echo "[does btrfs-trim.sh read BTRFS_TRIM_PERIOD?] -> $(grep -c TRIM_PERIOD /usr/share/btrfsmaintenance/btrfs-trim.sh)"
echo "[fstrim.timer (util-linux): preset and state]"
grep -rh fstrim /usr/lib/systemd/system-preset/ 2>/dev/null | sed 's/^/  /'
printf '  fstrim.timer -> %s (%s)\n' "$(systemctl is-enabled fstrim.timer 2>&1)" "$(rpm -qf /usr/lib/systemd/system/fstrim.timer 2>&1)"
grep -hE '^(OnCalendar|Condition|Persistent|RandomizedDelaySec)' /usr/lib/systemd/system/fstrim.timer | sed 's/^/  fstrim.timer: /'
grep -hE '^ExecStart' /usr/lib/systemd/system/fstrim.service | sed 's/^/  fstrim.service: /'
