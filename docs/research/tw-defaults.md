# What stock Tumbleweed already sets (tested 2026-12-03)

Run it yourself: `docker run --rm -v "$PWD/tests/tw-defaults:/t:ro" opensuse/tumbleweed bash /t/survey.sh`

Versions: systemd/udev 262.2, libzypp 17.38.17, suse-module-tools 16.1.7,
aaa_base 84.87, kernel-default 7.3.6, zram-generator 1.2.1.

| Item (docs/system-config.md) | Stock Tumbleweed | Consequence for Varanus |
|---|---|---|
| `vm.max_map_count` | Not set in any sysctl.d file (kernel default 65530) | Set it (varanus-settings 0.1.0) |
| `kernel.split_lock_mitigate` | Not set (kernel default 1) | Set 0 (decisions.md "Split-lock slowdown off") |
| vm writeback / swappiness / page-cluster | Not set | swappiness/page-cluster set for zram in 0.2.0 (research/zram.md); writeback in 0.6.0 (research/writeback.md) |
| I/O scheduler | `60-io-scheduler.rules` (suse-module-tools) only forces `none` on multipath and loop devices; HDD/SSD lines are commented out. Kernel picks `none` for multiqueue (NVMe), `mq-deadline` for single-queue | Only HDD → `bfq` needs a rule |
| BFQ / Kyber / mq-deadline | All built in (`=y`) | No module loading needed |
| ntsync | `CONFIG_NTSYNC=m`, module has **no aliases**, no modules-load file | Needs modules-load.d (varanus-settings 0.1.0) |
| sched_ext | `CONFIG_SCHED_CLASS_EXT=y`; `scx` 1.1.5 packaged, `scx.service` disabled by preset | Enable `scx.service` by preset (research/sched-ext.md) |
| `ananicy-cpp` | **Not packaged** | Package it in `:Gaming` |
| zram | `CONFIG_ZRAM=m`; `zram-generator` packaged but ships no config, so it does nothing | Shipped in varanus-settings 0.2.0 (research/zram.md) |
| nofile limit | systemd compiled-in default `1024:524288` | Already enough for esync; nothing to do |
| memlock limit | systemd compiled-in default 8M | Keep it: no consumer needs more (2026-12-09) |
| zypp drop-ins | `/usr/etc/zypp/zypp.conf.d/` is read (libzypp provides `libzypp(econf)`). `zypp-no-recommends` (microos-tools) ships `solver.onlyRequires = true` there; the container image installs it | Ship our own `50-varanus.conf` (decisions.md) |

Also verified while packaging varanus-settings 0.1.0:
- The modules-load file makes rpm generate `Requires: (kmod(ntsync.ko) if kernel)`
  (suse-module-tools' dependency generator). Any kernel we ship must provide it.
- The `sysctl-file-unauthorized` rpmlint error (badness 10) can't be filtered via
  rpmlintrc. It only fails builds under `rpmlint-strict`, which Factory's prjconf
  enables only for `openSUSE:Factory*` projects. `osc build` against our `:Core` passes.
- On the CachyOS dev host (same upstream ntsync driver), `/dev/ntsync` is `crw-rw-rw-`,
  so no udev permission rule is needed. Not yet checked on a booted Varanus system.
