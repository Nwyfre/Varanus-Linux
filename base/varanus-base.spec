#
# spec file for package varanus-base
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-base
Version:        0.6.0
Release:        0
Summary:        Varanus Linux essential packages
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true and installs
# no patterns, so this package is what keeps the essentials installed
# (docs/decisions.md "Patterns and recommends").
# - Base system (docs/research/installer.md): without patterns nothing else installs
#   these, and an installer then makes a system with no zypper and no useradd. They are
#   what patterns-base-minimal_base and patterns-base-base Require (user(nobody) as
#   system-user-nobody, ntp-daemon as chrony, build-key as openSUSE-build-key), plus
#   zypper (only Recommended by patterns-base-base), update-bootloader and sudo.
# - SELinux: what patterns-base-selinux Requires, with the targeted policy, so the
#   system keeps Tumbleweed's default LSM (docs/decisions.md "Keep Tumbleweed's safety
#   defaults").
# - Tools: a desktop subset of what patterns-base-enhanced_base Recommends (core text and
#   archive tools, editors, man, hardware and network tools, filesystems including NTFS
#   and exFAT for game drives, fuse for AppImages, firewalld, fwupd, all locales), and
#   openssh-clients in place of the pattern's Required openssh (no server on a desktop).
# - Audio: pipewire Requires rtkit (realtime audio threads), but wireplumber only
#   Recommends pipewire-pulseaudio, the PulseAudio server that Proton (winepulse) and
#   most games use, and pipewire-pulseaudio only Recommends pipewire-alsa.
# - GameMode: gamemoderun preloads libgamemodeauto into the game. The plain soname
#   (no "()(64bit)") is the 32-bit library from libgamemodeauto0-32bit, for 32-bit
#   games. That shim loads libgamemode.so.0 at runtime, but Tumbleweed's
#   libgamemodeauto0-32bit doesn't require libgamemode0-32bit (the 64-bit one does),
#   so require that 32-bit soname too. Users must be in the "gamemode" group for
#   GameMode's CPU/GPU tweaks and renice to apply (the installer adds the first user).
# - scx: sched-ext CPU schedulers. varanus-settings' preset enables scx.service, which
#   runs Tumbleweed's default scx_flash (docs/decisions.md "sched-ext").
# - varanus-secureboot: enrolls the kernel-cachyos signing cert in MOK under Secure
#   Boot when root is locked, and reminds the user at login until it is enrolled
#   (docs/decisions.md "kernel-cachyos MOK enrollment").
# - Firmware (docs/decisions.md "Firmware"): kernels only Recommend kernel-firmware,
#   and the subpackages' hardware Supplements fire only on "zypper inr", so require
#   the desktop set: every kernel-firmware-* subpackage except server/datacenter NIC
#   firmware (bnx2, chelsio, dpaa2, liquidio, mellanox, nfp, prestera, qlogic), plus
#   SOF audio firmware. CPU microcode is pulled in with the kernel, but require it
#   so it can't go missing. When Tumbleweed adds or renames a subpackage, update
#   this list (tools/tw-pkg search kernel-firmware).
# - GPU drivers (docs/decisions.md "GPU drivers"): the hardware Vulkan drivers only
#   Supplement "kernel-default and modalias(...)", Mesa-libva only Supplements Mesa and
#   intel-media-driver has plain modalias Supplements, so without these Requires a system
#   has lavapipe (CPU Vulkan) and no hardware video decode. NVK (libvulkan_nouveau) is
#   for NVIDIA GPUs without the proprietary driver; Mesa-vulkan-anti-lag is what
#   libvulkan_radeon Recommends (docs/research/gpu-drivers.md).
# - libinput-udev: libinput10 only Recommends its udev rules (device groups, touchpad
#   fuzz), which gamescope and every Wayland compositor use.
# - Snapshots and kernel cleanup (docs/research/installer.md, Agama run 2026-12-10): Agama
#   adds only snapper. Tumbleweed gets snapper-zypp-plugin (zypper pre/post snapshots)
#   from snapper's Recommends, btrfsmaintenance from btrfsprogs' Recommends, the boot
#   menu's snapshot plugin from patterns-base-bootloader, and purge-kernels-service from
#   patterns-base-base. The snapshot plugin follows whichever bootloader is installed.
# - iproute2 (ip, ss) and hostname: only Recommended by patterns-base-base.
# - openSUSE-repos: Tumbleweed's repo definitions. Any flavor (-Tumbleweed from the
#   installer, -Tumbleweed-NVIDIA, Slowroll) satisfies it; without one nothing updates.
Requires:       (grub2-snapper-plugin if grub2-x86_64-efi)
Requires:       (sdbootutil-snapper if sdbootutil)
Requires:       Mesa-libva
Requires:       Mesa-vulkan-anti-lag
Requires:       aaa_base
Requires:       acl
Requires:       attr
Requires:       bash
Requires:       bash-completion
Requires:       btrfsmaintenance
Requires:       btrfsprogs
Requires:       bzip2
Requires:       ca-certificates-mozilla
Requires:       chrony
Requires:       coreutils
Requires:       coreutils-systemd
Requires:       cpio
Requires:       cpupower
Requires:       cryptsetup
Requires:       curl
Requires:       diffutils
Requires:       dmidecode
Requires:       dosfstools
Requires:       e2fsprogs
Requires:       ethtool
Requires:       exfatprogs
Requires:       file
Requires:       filesystem
Requires:       findutils
Requires:       firewalld
Requires:       fuse
Requires:       fwupd
Requires:       gamemode
Requires:       gawk
Requires:       glibc
Requires:       glibc-locale
Requires:       glibc-locale-base
Requires:       gpg2
Requires:       grep
Requires:       gzip
Requires:       hostname
Requires:       intel-media-driver
Requires:       iproute2
Requires:       iputils
Requires:       iw
Requires:       kernel-firmware-amdgpu
Requires:       kernel-firmware-ath10k
Requires:       kernel-firmware-ath11k
Requires:       kernel-firmware-ath12k
Requires:       kernel-firmware-atheros
Requires:       kernel-firmware-bluetooth
Requires:       kernel-firmware-brcm
Requires:       kernel-firmware-i915
Requires:       kernel-firmware-intel
Requires:       kernel-firmware-iwlwifi
Requires:       kernel-firmware-marvell
Requires:       kernel-firmware-media
Requires:       kernel-firmware-mediatek
Requires:       kernel-firmware-mwifiex
Requires:       kernel-firmware-network
Requires:       kernel-firmware-nvidia
Requires:       kernel-firmware-platform
Requires:       kernel-firmware-qcom
Requires:       kernel-firmware-radeon
Requires:       kernel-firmware-realtek
Requires:       kernel-firmware-serial
Requires:       kernel-firmware-sound
Requires:       kernel-firmware-ti
Requires:       kernel-firmware-ueagle
Requires:       kernel-firmware-usb-network
Requires:       kmod
Requires:       less
Requires:       libgamemode.so.0
Requires:       libgamemodeauto.so.0
Requires:       libinput-udev
Requires:       libnss_usrfiles2
Requires:       libvulkan_intel
Requires:       libvulkan_nouveau
Requires:       libvulkan_radeon
Requires:       man
Requires:       nano
Requires:       ncurses-utils
Requires:       ntfs-3g
Requires:       ntfsprogs
Requires:       openSUSE-build-key
Requires:       openSUSE-repos
Requires:       openssh-clients
Requires:       pam
Requires:       pam-config
Requires:       parted
Requires:       pciutils
Requires:       pipewire
Requires:       pipewire-alsa
Requires:       pipewire-pulseaudio
Requires:       policycoreutils
Requires:       procps
Requires:       psmisc
Requires:       purge-kernels-service
Requires:       rpm
Requires:       rsync
Requires:       scx
Requires:       sed
Requires:       selinux-autorelabel
Requires:       selinux-policy-targeted
Requires:       selinux-tools
Requires:       shadow
Requires:       snapper
Requires:       snapper-zypp-plugin
Requires:       sof-firmware
Requires:       sudo
Requires:       system-user-nobody
Requires:       systemd
Requires:       tar
Requires:       terminfo-base
Requires:       timezone
Requires:       ucode-amd
Requires:       ucode-intel
Requires:       unzip
Requires:       update-bootloader
Requires:       usbutils
Requires:       util-linux
Requires:       varanus-secureboot
Requires:       varanus-settings
Requires:       vim
Requires:       which
Requires:       wireless-regdb
Requires:       wireplumber
Requires:       wtmpdb
Requires:       xz
Requires:       zypper
BuildArch:      noarch

%description
Metapackage that hard-requires what every Varanus Linux system needs, since
Varanus ignores Recommends and installs no patterns:
- The base system Tumbleweed's base patterns provide: zypper, shadow, rpm,
  systemd, sudo, update-bootloader, SELinux with the targeted policy, and
  common command-line, hardware, network and filesystem tools
- varanus-settings (system defaults)
- PipeWire with its PulseAudio and ALSA servers, for game and desktop audio
- GameMode, including the 32-bit libraries for 32-bit games
- sched-ext CPU schedulers (scx), started at boot by scx.service
- varanus-secureboot, which helps enroll kernel signing keys for Secure Boot
- Firmware for desktop and laptop hardware (GPUs, Wi-Fi, Bluetooth, audio) and
  CPU microcode
- Vulkan drivers for AMD, Intel and NVIDIA (NVK) GPUs, and VA-API drivers for
  hardware video decoding and encoding

%prep
cp %{SOURCE0} .

%build

%install

%check
# Nothing to test: a metapackage installs only its license.

%files
%license LICENSE

%changelog
