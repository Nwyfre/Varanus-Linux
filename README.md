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
| `settings/` | `varanus-settings`: sysctl, udev, zypp drop-in, systemd presets |
| `base/` | `varanus-base`: meta-package with hard requires on essentials |
| `patterns/` | `patterns-varanus`: opt-in patterns for existing Tumbleweed users |
| `branding/` | Release and branding packages |
| `images/` | KIWI live ISO description |
| `.github/workflows/` | Scheduled upstream checks, ISO boot tests, `osc release` |
| `docs/` | Design notes and decisions |
| `osc/` | osc working copies (gitignored) |

## License

[MIT](LICENSE), except where a file says otherwise in an SPDX header:

- Kernel patches and kernel config: `GPL-2.0-only` (derived from Linux)
- Artwork (wallpapers, themes): `CC-BY-SA-4.0`
- Packaged upstream software keeps its own license

The name and logo are covered by [TRADEMARKS.md](TRADEMARKS.md), not by the license.
