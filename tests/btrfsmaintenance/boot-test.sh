#!/bin/bash
# SPDX-License-Identifier: MIT
# Boot systemd in a throwaway Tumbleweed container with btrfsmaintenance installed and show
# which maintenance timers are active and when they fire next. See
# docs/research/btrfsmaintenance.md.
# Run: tests/btrfsmaintenance/boot-test.sh   (needs docker; runs a --privileged container)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
name=varanus-btrfsmaint-$$
cleanup() { docker rm -f "$name" >/dev/null 2>&1 || true; }
trap cleanup EXIT

# Install, then exec systemd as PID 1. The install runs before systemd, as in an installer.
docker run -d --name "$name" --privileged --cgroupns=host -v /sys/fs/cgroup:/sys/fs/cgroup:rw \
  --tmpfs /run --tmpfs /tmp -v "$here:/t:ro" opensuse/tumbleweed \
  bash /t/boot-inner.sh >/dev/null

for _ in $(seq 1 120); do
  state=$(docker exec "$name" systemctl is-system-running 2>/dev/null || true)
  case $state in running|degraded) break ;; esac
  sleep 2
done
echo "[system state] -> ${state:-unknown}"
docker exec "$name" rpm -q btrfsmaintenance util-linux-systemd
echo "[timers]"
docker exec "$name" systemctl list-timers --all --no-pager 'btrfs-*' 'fstrim*' | sed 's/^/  /'
echo "[effective OnCalendar]"
for t in btrfs-balance btrfs-scrub btrfs-trim btrfs-defrag fstrim; do
  printf '  %s.timer: %s\n' "$t" "$(docker exec "$name" systemctl show -P TimersCalendar "$t.timer")"
done
echo "[btrfsmaintenance-refresh.path] -> $(docker exec "$name" systemctl is-active btrfsmaintenance-refresh.path)"
# Changing the sysconfig is what applies its PERIOD values: the path unit runs the refresh.
docker exec "$name" sed -i 's/^BTRFS_SCRUB_PRIORITY=.*/BTRFS_SCRUB_PRIORITY="idle"/' /etc/sysconfig/btrfsmaintenance
docker exec "$name" touch /etc/sysconfig/btrfsmaintenance
sleep 5
echo "[after touching the sysconfig: timer state and OnCalendar]"
for t in btrfs-balance btrfs-scrub btrfs-trim btrfs-defrag; do
  printf '  %s.timer: %s, %s\n' "$t" "$(docker exec "$name" systemctl is-enabled "$t.timer" 2>&1)" \
    "$(docker exec "$name" systemctl show -P TimersCalendar "$t.timer")"
done
