# zram on Tumbleweed (tested 2026-12-04)

Run it yourself: `docker run --rm -v "$PWD/tests/zram:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Setup: zram-generator 1.2.1-2.1 and kernel-default 7.3.6-2.1. The generator runs against
a fake root (`ZRAM_GENERATOR_ROOT`, 16 GiB `MemTotal`) and only writes the units it
would create. Without that variable it exits with "Running in a container".

| Case | Generated units |
|---|---|
| No config (stock Tumbleweed) | none, so zram-generator does nothing |
| Drop-in `/usr/lib/systemd/zram-generator.conf.d/60-varanus-zram.conf` | `dev-zram0.swap`, `Priority=100`, `Options=discard` |
| Same drop-in + empty `/etc/systemd/zram-generator.conf.d/60-varanus-zram.conf` | none (masked) |

| Kernel / sysctl item | Stock Tumbleweed |
|---|---|
| `CONFIG_ZRAM` | `m`; the zstd and lz4 backends are built in; default algorithm `lzo-rle` |
| `CONFIG_ZSWAP` | `y`, but `CONFIG_ZSWAP_DEFAULT_ON` is not set, so zswap is off |
| swappiness, page-cluster, watermark, vfs_cache_pressure | not set in any sysctl.d file (kernel defaults) |

- Config search paths compiled into the generator: `/usr/lib`, `/usr/local/lib`, `/etc`
  and `/run`, each with `systemd/zram-generator.conf` and `systemd/zram-generator.conf.d/`.
  The binary also checks a `systemd.zram` kernel option that turns the generator off.
- The zram-generator package ships no config and doesn't own `zram-generator.conf.d/`,
  so varanus-settings owns that directory.
- An empty same-name file in `/etc` disables our drop-in. Not tested: the order in which
  values from several drop-ins override each other. Device setup (`--setup-device`)
  writes to the real `/sys`, so it needs a real zram device. Upstream documents that
  drop-ins apply in name order, with `/etc` overriding a same-name `/usr/lib` file.
- zswap is off in kernel-default. If it were on, swapped pages would be compressed by
  zswap and then again by zram. kernel-cachyos must keep `CONFIG_ZSWAP_DEFAULT_ON`
  unset, or varanus-settings must add `zswap.enabled=0`.
- `install-test.sh` runs the generator with `ZRAM_GENERATOR_ROOT=/` after installing the
  RPM, which proves the installed drop-in parses and yields `dev-zram0.swap`.
  `verify.sh` checks size, algorithm and sysctls on a booted system.

Values chosen (2026-12-04): CachyOS-Settings at commit a34509d12702: `zram-size = ram`,
`zstd`, `swap-priority = 100`, `vm.swappiness = 100`, `vm.page-cluster = 0`.
The alternatives were the Pop!_OS/ArchWiki style (swappiness 180 plus watermark tuning)
and the Fedora style (zram capped at 8 GiB, swappiness 60). Reasons are in the comments
of `settings/60-varanus-zram.conf` and `settings/60-varanus-swap.conf`.

Sources: https://github.com/CachyOS/CachyOS-Settings ,
https://docs.kernel.org/admin-guide/sysctl/vm.html , https://github.com/systemd/zram-generator
