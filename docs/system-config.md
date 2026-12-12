# Planned system configuration (KDE edition)

Draft lists. Verify each item against current Tumbleweed when implementing.

## varanus-settings (desktop-agnostic; files under /usr/lib, user overrides in /etc)
Stock Tumbleweed values for each item: `docs/research/tw-defaults.md`.
- [x] sysctl: `vm.max_map_count = 1048576`, `kernel.split_lock_mitigate = 0` (0.1.0)
- [x] Writeback: `vm.dirty_ratio` 10, `vm.dirty_background_ratio` 3, per-device caps for
      USB (16 MiB) and HDD/removable/SD (256 MiB) disks (0.6.0; decisions.md "Writeback")
- [x] udev I/O scheduler: HDD `bfq` (0.1.0). NVMe `none` and SATA SSD `mq-deadline`
      are already the kernel defaults
- [x] `ntsync` in modules-load.d for Wine/Proton (0.1.0)
- [x] zypp drop-in `/usr/etc/zypp/zypp.conf.d/50-varanus.conf`: `solver.onlyRequires = true` (0.1.0)
- [x] zram via `zram-generator` (zram-size = ram, zstd) + swappiness 100, page-cluster 0
      (0.2.0; docs/research/zram.md)
- [x] sched-ext: Tumbleweed's `scx.service` with `scx_flash`, enabled by preset (0.3.0), not
      `scx_loader` (decisions.md; docs/research/sched-ext.md)
- [x] `ananicy-cpp` + CachyOS rules: packaged in `:Gaming` (2026-12-04); required by
      varanus-gaming 0.1.0, `ananicy-cpp.service` enabled by varanus-settings 0.4.0 preset
- [x] Audio stack as hard Requires in varanus-base 0.1.0: pipewire, wireplumber,
      pipewire-pulseaudio, pipewire-alsa (wireplumber only Recommends the PulseAudio
      server that Proton/winepulse uses). No global low-latency profile: Tumbleweed's
      PipeWire 1.6.12 already serves low-latency requests (min-quantum 32, PulseAudio
      clients down to 256/48000 = 5.3 ms), so lowering the default quantum would only add
      CPU wakeups and crackle risk (checked 2026-12-04)
- [x] GameMode in varanus-base 0.1.0, with the 32-bit libgamemodeauto and libgamemode.
      Its polkit rule and `limits.d` renice apply only to the `gamemode` group, so the
      installer must add the first user (`usermod -aG gamemode $USER` for existing users)
- [x] Limits: nothing to change. `nofile`: systemd's default 1024:524288 already covers
      esync. `memlock`: systemd's 8M stays; no consumer needs more, and CachyOS-Settings
      doesn't raise it either (checked 2026-12-09)
- Not settings files: Btrfs zstd compression goes in the image/installer fstab (roadmap
  Phase 5), fontconfig tweaks in `varanus-desktop-kde`
- [x] systemd presets enabling the above (`80-varanus.preset`: scx, ananicy-cpp, lactd).
      Images still enable them explicitly in KIWI `config.sh` (roadmap Phase 2)
- Keep: SELinux, firewalld, snapper, CPU mitigations. Skip: TLP (conflicts with power-profiles-daemon)

## Preinstalled gaming software (varanus-base / gaming meta-package)
Sources and versions: decisions.md "Gaming package set" (audited 2026-12-05).
- Launchers: Steam (+ steam-devices), Lutris, Heroic (Tumbleweed's 2.22.4 is uninstallable
  on 2026-12-05: needs `libwoff2dec.so.1.0.2`), Bottles (ours, `:Gaming`), ProtonPlus
- Compatibility: wine-staging (+ wine-gecko, wine-mono, and `selinux-policy-targeted-gaming`
  with SELinux, all Recommends upstream), winetricks, protontricks. Proton comes from
  Steam or ProtonPlus; no Proton RPM
- Tools: gamescope, MangoHud, GameMode, vkBasalt, GOverlay (64- and 32-bit where they apply)
- Graphics: Mesa, Vulkan for AMD, Intel and NVIDIA via NVK (64- and 32-bit), the AMD
  anti-lag layer, VA-API (Mesa-libva, intel-media-driver), all required by varanus-base
  0.5.0 / varanus-gaming 0.4.0 (decisions.md "GPU drivers"); LACT (`lactd.service`)
- Firmware and CPU microcode: required by varanus-base (decisions.md "Firmware")
- Controllers: steam-devices and game-devices-udev (ours, `:Gaming`, without the Stadia
  flashing rules), both required by varanus-gaming (docs/research/game-devices-udev.md);
  xpadneo/xone KMPs built for kernel-cachyos (KMP-only, Tumbleweed userspace; decisions.md "KMPs for kernel-cachyos")
- Flatpak with Flathub preconfigured. From Flathub: OBS Studio, Discord
- [x] Recommends audit (2026-12-09, docs/research/gaming-recommends.md): varanus-gaming
  0.4.0 adds ca-certificates-steamtricks, the AppIndicator typelib (Lutris) and vkSumi
  (GOverlay); varanus-base 0.5.0 adds libinput-udev. GTK/WebKit desktop Recommends (gvfs,
  udisks2, xdg-desktop-portal-gtk, fonts) are left to `varanus-desktop-kde`

## varanus-desktop-kde (Phase 5)
- Package list from the Recommends audit (2026-12-12): the entries marked
  `varanus-desktop-kde (planned)` in `docs/recommends-baseline.txt` (KDE apps, SDDM, Plasma
  add-ons, KWallet PAM, Breeze, fonts and sounds for GTK apps, gvfs, ...).
  Not in the audit but needed: `flatpak`, `flatpak-remote-flathub`, `discover6-backend-flatpak`,
  `google-noto-coloremoji-fonts`
- Baloo (`kf6-baloo-file`) with a vendor default that excludes game libraries (Steam, Lutris,
  Heroic, Bottles folders) and turns off content indexing, so installing a game doesn't
  trigger indexing I/O (user, 2026-12-12). Check where KF6 Baloo reads a vendor/system
  default before implementing
- Browser: Brave from Brave's RPM repo (decisions.md "Browser"). Check that
  plasma6-browser-integration's native messaging host is found by Brave

## First-boot helper (standalone, not KDE-specific)
- Opt-in: Packman (codecs), NVIDIA repo + driver. Neither can be built or bundled on public OBS
- Browsers: Chrome, Chromium, Firefox, Vivaldi (decisions.md "Browser")

## Left out of the KDE edition (installable later, never locked)
- Kontact/Akonadi suite (KMail, KOrganizer, …), bundled KDE games
- Remaining YaST modules (Myrlyn kept for package management)
- PackageKit (Discover uses the Flatpak backend only)
- LibreOffice, printing and scanning stacks: offered as optional
