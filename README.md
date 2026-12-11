# Varanus Linux

A gaming- and performance-focused distribution based on openSUSE Tumbleweed,
built on the openSUSE Build Service (OBS).

- KDE Plasma edition first, with COSMIC and other desktops planned
- CachyOS-patched kernel (`kernel-cachyos`), rebuilt automatically on new upstream releases
- Curated packages rebuilt for x86-64-v3, tracking openSUSE:Factory automatically
  (v4 and Zen 4 builds planned)
- Preconfigured for gaming, with gaming software preinstalled
- No patterns installed and no automatic recommends, so removed software stays removed

Varanus Linux is an independent project and is not affiliated with or endorsed by openSUSE.

## Layout

| Path | Contents |
|---|---|
| `obs/` | OBS project meta + prjconf, applied with `osc meta` |
| `kernel-cachyos/` | Kernel spec, config, CachyOS patch handling |
| `xpadneo/` | `xpadneo-kmp-cachyos`, KMP-only copy of Factory's xpadneo (`:Kernel`) |
| `xone/` | `xone-kmp-cachyos`, KMP-only copy of Factory's xone, signed (`:Kernel`) |
| `nvidia-open-driver-G07-signed/` | `nvidia-open-driver-G07-signed-kmp-cachyos`, KMP-only copy of Factory's non-CUDA G07 (`:Kernel`) |
| `settings/` | `varanus-settings`: sysctl, udev, zypp drop-in, systemd presets |
| `base/` | `varanus-base`: meta-package with hard requires on essentials |
| `secureboot/` | `varanus-secureboot`: MOK enrollment helper + login notification for Secure Boot |
| `unpattern/` | `varanus-unpattern`: one-time pattern removal for systems moved from Tumbleweed |
| `cpu-check/` | `varanus-cpu-check`: refuses installation on CPUs below x86-64-v3 |
| `needs-x86-64-v3-cpu/` | `varanus-needs-x86-64-v3-cpu`: marker built as RPM arch `x86_64_v3`, required by meta packages |
| `nvidia/` | `varanus-nvidia`: meta-package requiring NVIDIA's G07 userspace and our KMP if kernel-cachyos (`:Kernel`) |
| `gaming/` | `varanus-gaming`: meta-package requiring our `:Gaming` packages (`:Gaming`) |
| `ananicy-cpp/` | `ananicy-cpp` auto nice daemon (`:Gaming`) |
| `ananicy-rules-cachyos/` | CachyOS rules for ananicy-cpp (`:Gaming`) |
| `bottles/` | `Bottles` Wine prefix manager, imported from games:tools (`:Gaming`) |
| `game-devices-udev/` | `game-devices-udev` controller udev rules, without the Stadia flashing rules (`:Gaming`) |
| `patterns/` | `patterns-varanus`: opt-in patterns for existing Tumbleweed users |
| `branding/` | Release and branding packages |
| `images/` | KIWI live ISO description |
| `.github/workflows/` | Scheduled upstream checks, ISO boot tests, `osc release` |
| `docs/` | Design notes and decisions |
| `tests/` | Reproducible experiments and package tests |
| `tools/` | Dev tooling: `tw` (Tumbleweed tools container), `check`, `local-build`, `tw-pkg`, `kernel-bump`, `kmp-sync`, `recommends-drift` |
| `.claude/` | Claude Code config: rules, skills, hooks, agents |
| `.githooks/` | Git hooks (`git config core.hooksPath .githooks`) |
| `osc/` | osc working copies (gitignored) |
| `build-out/` | Local build output (gitignored) |

## Development

Requires Docker. Everything that needs Tumbleweed tooling runs in a container:

```bash
git config core.hooksPath .githooks   # once per clone: lint on commit
tools/check                           # lint the repo
tools/local-build tests/local-build   # toolchain smoke test (builds an RPM)
tools/tw-pkg info gamemode            # query current Tumbleweed
tools/tw                              # shell in the tools container
```

## License

[MIT](LICENSE), except where a file says otherwise in an SPDX header:

- Kernel patches and kernel config: `GPL-2.0-only` (derived from Linux)
- Artwork (wallpapers, themes): `CC-BY-SA-4.0`
- Packaged upstream software keeps its own license

The name and logo are covered by [TRADEMARKS.md](TRADEMARKS.md), not by the license.
