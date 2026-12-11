# How GeckoLinux runs Tumbleweed without Recommends (studied 2026-12-11)

GeckoLinux (dormant, last ISOs August 2022) is the closest precedent for Varanus's
"Patterns and recommends" decision. Before this note, the only record of it was two lines
in pattern-reinstall.md taken from its website. This note covers what its published build
inputs actually do.

Run it yourself (downloads the Plasma description and prints the facts below):
`bash tests/geckolinux/show.sh`

Source material: the `geckolinux-release` branch of github.com/geckolinux/geckolinux-project,
which holds one tarball per edition. Each tarball is a KIWI image description
(`config.xml`, `config.sh`, a `root/` overlay) plus the Calamares configuration. Read here:
`000_GeckoLinux_ROLLING_skeleton`, `GeckoLinux_ROLLING_BareBones`, `GeckoLinux_ROLLING_Plasma`
(config version 999.220115). KIWI behavior comes from the OSInside/kiwi source (`main` and
v9.24.30): `kiwi/package_manager/zypper.py`, `kiwi/system/prepare.py`, `kiwi/xml_state.py`.

## What it does

| Question | GeckoLinux Rolling | Varanus today |
|---|---|---|
| zypp setting | Replaces `/etc/zypp/zypp.conf` whole (overlay file): `solver.onlyRequires = true`, **`solver.cleandepsOnRemove = true`**, kernel multiversion | Vendor drop-in `/usr/etc/zypp/zypp.conf.d/50-varanus.conf`: `solver.onlyRequires = true` |
| Recommends at install time | None. KIWI passes `--no-recommends` unless a `<packages>` section sets `patternType="plusRecommended"`. No GeckoLinux config sets it, so the image is the explicit list plus Requires only | None (Agama with our product file, onlyRequires) |
| How the package set is chosen | A hand-written list in `config.xml`, 313 packages in the Plasma edition. The live image is copied to disk by Calamares `unpackfs` | `varanus-base` / `varanus-gaming` Requires plus the Agama product's mandatory packages |
| Pattern packages | **Kept installed.** The Plasma list names 14 `patterns-*` packages (minimal_base, base, enhanced_base, sw_management, x11, apparmor, fonts, fonts_opt, printing, YaST ones). Nothing removes them: no `zypper rm` in `config.sh` or any Calamares module | Removed (installer post script, `varanus-unpattern`), except the glibc-hwcaps pattern |
| What keeps the essentials current after install | Nothing GeckoLinux-specific. Updates are plain Tumbleweed `zypper dup`. The kept patterns' **Requires** still apply; their Recommends don't | `varanus-base` updates, which we maintain |
| Post-install steps (Calamares) | Removes Calamares itself, `grub2-x86_64-efi` on BIOS, sets up snapper configs. No package-set changes | Agama post script (pattern removal, AutoInstalled cleanup) |

The hand-written list contains the same "only Recommended" packages our VM runs found one
at a time: `zypper`, `snapper-zypp-plugin`, `grub2-snapper-plugin`, `iproute2`, `sudo`,
`nano`, `vim`, `libinput-udev`, `pipewire-alsa`, `pipewire-pulseaudio`, `sof-firmware`,
`ntfs-3g`, `exfatprogs`, `cpupower`. GeckoLinux paid the same cost we're paying, at image
build time instead of in a meta-package.

Requires of the base patterns today (tools/tw-pkg, 2026-12-11), which a kept pattern keeps
delivering:
- `patterns-base-minimal_base`: filesystem, distribution-release, branding, build-key.
- `patterns-base-base`: coreutils, aaa_base, systemd, glibc, bash, util-linux, shadow, rpm,
  procps, ca-certificates-mozilla, timezone, pam, libnss_usrfiles2, pam-config,
  terminfo-base, glibc-locale-base, user(nobody), coreutils-systemd, wtmpdb, ntp-daemon,
  pattern minimal_base, and purge-kernels-service (if product(openSUSE)). Nearly all of
  `varanus-base`'s "Base system" group is this list.
- `patterns-base-enhanced_base`: openssh (the server, which Varanus doesn't want) and
  pattern base. Its roughly 100 tools are Recommends only.

## Problems it had (GitHub issues)
- #142 (2020): `man` and `gnome-keyring-pam` missing. The maintainer: since GeckoLinux
  doesn't install Recommends, "sometimes this exposes packaging anomalies". gnome-keyring
  was added to the list. `man` was declined to save space.
- #163: after `zypper dup`, a black screen until `sof-firmware` and `ucode-intel` updates
  were installed by hand (inferred: a frozen list didn't pick up new firmware packages).
- #553 (2025): upgrading Rolling from the 2022 snapshot "is extremely stressful due to
  package conflicts". The maintainer replied that updates come from openSUSE. There is no
  mechanism that follows Tumbleweed's changes.

## Conclusions
- GeckoLinux had no technique that avoids the gaps. It used onlyRequires plus a
  hand-curated list, which is what Varanus does. The "packages missing because they're
  only Recommended" problem is the inherent cost of onlyRequires, and GeckoLinux accepted it.
- Varanus's meta-package approach is stronger on one point: `varanus-base` updates
  reach installed systems, while GeckoLinux's list was frozen at install time (#163, #553).
- Two GeckoLinux choices we haven't adopted, both open questions:
  1. **Keeping `patterns-base-minimal_base` and `patterns-base-base` installed.** Under
     onlyRequires their Recommends don't apply, and their Requires (the hard core above)
     track Tumbleweed automatically, including conditional ones like purge-kernels-service.
     That would drop most of the "Base system" group from `varanus-base`. It conflicts with
     the 2026-12-10 installer decision to remove all pattern packages.
  2. **`solver.cleandepsOnRemove = true`.** `zypper rm X` would also remove X's no-longer-needed
     dependencies. Untested on Varanus. docs/research/unpattern.md shows how many packages
     are marked auto-installed, so this could remove more than expected.
- Inferred, not tested: one systematic diff would find all remaining gaps at once instead
  of one VM run at a time. Compare stock Tumbleweed's KDE install with Recommends against
  Varanus's install set, then decide each difference.
- GeckoLinux's Plasma list is also useful input for the planned `varanus-desktop-kde`
  (printing, gvfs, udisks2, xdg-user-dirs, portals, ModemManager, os-prober for dual boot).

Sources: https://github.com/geckolinux/geckolinux-project (branch geckolinux-release),
https://github.com/geckolinux/geckolinux-project/issues/142 ,
https://github.com/geckolinux/geckolinux-project/issues/163 ,
https://github.com/geckolinux/geckolinux-project/issues/553 ,
https://github.com/OSInside/kiwi (kiwi/package_manager/zypper.py, kiwi/xml_state.py),
https://geckolinux.github.io/
