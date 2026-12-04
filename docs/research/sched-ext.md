# sched-ext on Tumbleweed (tested 2026-12-04)

Run it yourself: `docker run --rm -v "$PWD/tests/sched-ext:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Decision: decisions.md "sched-ext: Tumbleweed's `scx.service` with `scx_flash`, enabled by preset".

## What Tumbleweed ships

| Item | Finding (2026-12-04) |
|---|---|
| Kernel | `CONFIG_SCHED_CLASS_EXT=y`, `CONFIG_DEBUG_INFO_BTF=y`, `CONFIG_BPF_JIT=y` (openSUSE:Factory `kernel-source`, `config/x86_64/default`) |
| Package | `scx` 1.1.5-1.1 (Oss), 184.5 MiB installed. No Recommends, so nothing to audit |
| Schedulers | `/usr/bin/scx_*` (incl. `scx_flash`, `scx_lavd`, `scx_bpfland`, `scx_cosmos`), `scxtop` |
| `scx_loader`, `scxctl` | Not shipped, and no Tumbleweed package provides them |
| Service | `scx.service`: `EnvironmentFile=/etc/default/scx`, runs `${SCX_SCHEDULER_OVERRIDE:-$SCX_SCHEDULER} ${SCX_FLAGS_OVERRIDE:-$SCX_FLAGS}`, `Restart=on-failure`, `WantedBy=graphical.target` |
| Config | `/etc/default/scx` is a `%config` owned by `scx`, with `SCX_SCHEDULER=scx_flash`. Its comment listing schedulers is stale (names `scx_rustland`, which 1.1.5 removed) |
| Enabled? | No. Tumbleweed's `99-default-disable.preset` (`disable *`) applies, and no preset names `scx` |

The `scx.changes` file says openSUSE re-added `scx.service` "which was dropped by upstream in
favor of scx_loader". The SUSE Security Team found that scx_loader's system D-Bus service
had no authentication: any local user could switch schedulers and pass arbitrary flags to
root-run binaries (report 2025-11-06, bsc#1250449). Upstream moved scx_loader to
`sched-ext/scx-loader`. Its issue #12 was closed by PR #14 on 2025-11-07, and the auditor
said that "should address the most pressing issues" but still recommended API hardening.

## Enabling via preset (container experiment)

A test package shipped `enable scx.service` in `/usr/lib/systemd/system-preset/80-varanus.preset`.
`systemctl preset` works offline, so a plain container shows the result (`systemctl is-enabled`).

| Case | Preset file only | Preset + `%triggerin -- scx` |
|---|---|---|
| Preset package installed first, then scx | enabled | enabled |
| scx installed first, then preset package | **disabled** | enabled |
| Both in one zypper transaction | **disabled** (inferred: rpm ran scx's `%post` first) | enabled |
| User ran `systemctl disable`, then scx reinstalled | n/a | stays disabled |
| User disabled, then the preset package upgraded | n/a | stays disabled |

The trigger runs `systemctl preset scx.service` only when `$1 -eq 1 && $2 -eq 1`,
i.e. neither this package nor scx is being upgraded.

- scx's own `%post` applies presets (via `systemd-update-helper install-system-units`), but
  only if the preset file is already on disk. The install order isn't ours to control.
- The trigger covers both orders and never overrides a user's choice on upgrades.
- Inferred, not tested: upgrading an existing system where the preset package is
  *upgraded* in the same transaction that first installs scx leaves scx disabled
  (`$1` is 2). No Varanus system predates the preset, so this doesn't apply yet.
  KIWI images should still enable the service explicitly in `config.sh`.

Sources: https://security.opensuse.org/2025/11/06/scx-unauthorized-dbus.html ,
https://github.com/sched-ext/scx-loader/issues/12 ,
https://github.com/sched-ext/scx/blob/main/services/README.md
