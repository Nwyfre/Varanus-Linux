# Planned system configuration (KDE edition)

Draft lists. Verify each item against current Tumbleweed when implementing.

## varanus-settings (desktop-agnostic; files under /usr/lib, user overrides in /etc)
- sysctl: high `vm.max_map_count`, `kernel.split_lock_mitigate=0`, vm/writeback tuning
- udev I/O schedulers: NVMe `none`, SATA SSD `mq-deadline`, HDD `bfq`
- `ntsync` in modules-load.d (Wine/Proton)
- sched-ext via `scx_loader` (gaming-oriented scheduler); `ananicy-cpp` + CachyOS rules
- zram via `zram-generator`
- PipeWire low-latency profile; raised `memlock`/`nofile` limits; GameMode
- zypp drop-in `/usr/etc/zypp/zypp.conf.d/50-varanus.conf`: `solver.onlyRequires = true`
- Btrfs zstd compression; fontconfig rendering tweaks
- systemd presets enabling the above
- Keep: SELinux, firewalld, snapper, CPU mitigations. Skip: TLP (conflicts with power-profiles-daemon)

## Preinstalled gaming software (varanus-base / gaming meta-package)
- Launchers: Steam (+ steam-devices), Lutris, Heroic, Bottles, ProtonUp-Qt
- Compatibility: wine-staging, winetricks, protontricks, a packaged Proton build
- Tools: gamescope, MangoHud, GameMode, vkBasalt, GOverlay (64- and 32-bit where they apply)
- Graphics: Mesa + Vulkan for AMD/Intel (64- and 32-bit), LACT or CoreCtrl
- Controllers: game-devices-udev; xpadneo/xone KMPs built for kernel-cachyos
- Flatpak with Flathub preconfigured. From Flathub: OBS Studio, Discord
- Audit: promote truly needed Recommends (e.g. 32-bit Vulkan for Steam) to Requires,
  because recommends are off

## First-boot helper (standalone, not KDE-specific)
- Opt-in: Packman (codecs), NVIDIA repo + driver. Neither can be built or bundled on public OBS

## Left out of the KDE edition (installable later, never locked)
- Kontact/Akonadi suite (KMail, KOrganizer, …), bundled KDE games
- Remaining YaST modules (Myrlyn kept for package management)
- PackageKit (Discover uses the Flatpak backend only)
- LibreOffice, printing and scanning stacks: offered as optional
