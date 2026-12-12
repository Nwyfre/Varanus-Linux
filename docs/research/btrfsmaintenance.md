# btrfsmaintenance on Tumbleweed (tested 2026-12-12)

Run it yourself:
- Offline (unit files, presets, enable state):
  `docker run --rm -v "$PWD/tests/btrfsmaintenance:/t:ro" opensuse/tumbleweed bash /t/test.sh`
- Booted systemd (active timers, next run, what a sysconfig change does):
  `tests/btrfsmaintenance/boot-test.sh` (runs a `--privileged` container)

Question: what does btrfsmaintenance (which varanus-base requires) run on a fresh install,
and when? The sysconfig file alone doesn't answer it.

Setup: opensuse/tumbleweed image of 2026-12-12 (solver.onlyRequires, as Varanus).
`systemd util-linux-systemd` installed first, then `btrfsmaintenance` 0.5.2-3.1. With
onlyRequires, systemd brings `systemd-presets-common-SUSE` and
`systemd-presets-branding-openSUSE`, the presets Varanus has too. varanus-settings'
`80-varanus.preset` has no btrfs lines.

## Results
| Unit | Preset (SUSE) | Schedule as installed | Sysconfig default | After the sysconfig changes |
|---|---|---|---|---|
| btrfs-balance.timer | enable | monthly (1st, 00:00) | `weekly`, `/`, dusage `5 10`, musage `5` | enabled, weekly (Mon 00:00) |
| btrfs-scrub.timer | enable | monthly | `monthly`, `/`, priority `idle` | enabled, monthly |
| btrfs-trim.timer | enable | monthly | `none` | disabled |
| btrfs-defrag.timer | enable | monthly | `none`, paths `""` | disabled |
| btrfsmaintenance-refresh.path | enable | watches `/etc/sysconfig/btrfsmaintenance` | | |
| fstrim.timer (util-linux-systemd) | enable | weekly, `RandomizedDelaySec=100min` | | |

All btrfs timers: `Persistent=true`, `AccuracySec=1h`, no randomized delay. The balance and
scrub services run with `IOSchedulingClass=idle` and `CPUSchedulingPolicy=idle`. In the
booted container all four btrfs timers were active with next run 2027-01-01 00:00 UTC.
fstrim.timer is enabled but has `ConditionVirtualization=!container`, so it only shows as
inactive in a container. `fstrim.service` runs
`fstrim --listed-in /etc/fstab:/proc/self/mountinfo`, which covers every mounted filesystem
that supports discard.

## Why the sysconfig doesn't apply at install
- `%post` runs `btrfsmaintenance-refresh-cron.sh` with no argument. The sysconfig doesn't set
  `BTRFS_TIMER_IMPLEMENTATION`, so the script takes its cron branch, which only writes
  `/etc/cron.*` links (none were written, since there are no cron directories) and leaves the timers
  alone.
- The timers are enabled by the SUSE presets and keep their unit file `OnCalendar=monthly`.
- Only `btrfsmaintenance-refresh.service` (`... refresh-cron.sh systemd-timer`), started by
  the path unit when the sysconfig changes, writes `/etc/systemd/system/<timer>.d/schedule.conf`
  and enables or disables each timer by its PERIOD. Shown in the boot test: touching the
  file moved balance to weekly and disabled trim and defrag.
- `btrfs-trim.sh` never reads `BTRFS_TRIM_PERIOD` (and defrag does nothing with empty
  paths). So until the sysconfig is edited, a fresh install trims `/` monthly through
  btrfs-trim and weekly through fstrim.timer.

## Conclusions
- Fresh install, stock Tumbleweed and Varanus alike: monthly balance and scrub of `/`, a
  monthly btrfs-trim that duplicates fstrim.timer, and a monthly defrag run that does
  nothing. Weekly balance applies only after someone edits the sysconfig.
- `Persistent=true` with a fixed midnight time: a desktop that's off at 00:00 on the 1st
  runs the missed jobs right after its next boot. Not tested here (needs a real clock
  jump or a stamp file). Inferred from systemd.timer(5).
- Inferred, not measured: `IOSchedulingClass=idle` does nothing under the `none` scheduler,
  which the kernel picks for NVMe (settings/59-varanus-io-scheduler.rules leaves flash
  alone). A scrub reads all of `/`, so on NVMe it competes with a game at full priority
  for I/O. A measurement needs hardware.

## Varanus (decided with the user 2026-12-12)
varanus-settings 0.6.1 `80-varanus.preset`: `disable btrfs-trim.timer` and
`disable btrfs-defrag.timer`, the state Tumbleweed reaches once the sysconfig is applied.
Balance and scrub stay on (monthly). A `%triggerin -- btrfsmaintenance` re-applies the
preset when both are fresh installs in one transaction, as for scx. Tested both orders:
tests/varanus-settings/install-test.sh (btrfsmaintenance installed afterwards) and
tests/varanus-base/install-test.sh (one transaction). Not changed: the boot catch-up
and NVMe I/O priority points above. Revisit them with a measurement on hardware.

Sources: unit files, scriptlets and scripts from btrfsmaintenance-0.5.2-3.1 and
util-linux-systemd-2.42.4-2.1 as installed (printed by the tests above); systemd.timer(5).
