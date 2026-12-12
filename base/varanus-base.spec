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
Version:        0.6.2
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
# - Recommends audit (docs/research/recommends-drift.md, snapshot 20261210): what a
#   stock install gets only through Recommends from packages Varanus installs and every
#   desktop needs: UCM audio profiles (many laptop and USB devices are silent without
#   alsa-ucm-conf), power profiles, battery info, the hybrid-GPU switch, systemd's TPM2
#   libraries, log rotation, full terminfo, vim's runtime files, man pages, xfsprogs
#   (the installer offers XFS for /home), legacy iconv charsets (old game installers),
#   the JACK server on PipeWire, and audit and pam_pwquality (Tumbleweed's defaults).
#   What stock Tumbleweed gets through a plain Supplements "A and B", which onlyRequires
#   ignores, is required as "(X if A)", so it still arrives only with A: bash
#   completions, nmtui, Bluetooth tethering, the dconf GSettings backend (GTK apps such
#   as Steam keep no settings without it), AVIF/HEIC decoders, container SELinux policy,
#   POSIX man pages.
# - Translations (docs/research/lang-onlyrequires.md): onlyRequires still installs each
#   -lang package that provides locale(<pkg>:<lang>) for the requested languages, but
#   qt6-translations (Qt's own dialogs and buttons) and qtkeychain-qt6-lang provide no
#   locale() and arrive only through Recommends, so they would be missing in every
#   language.
#   The rest of the audit is skipped with a reason in docs/recommends-baseline.txt.
# - glibc-hwcaps libraries: Tumbleweed builds some libraries a second time for x86-64-v3
#   (<lib>-x86-64-v3, loaded from glibc-hwcaps/x86-64-v3 instead of <lib>). They only
#   Supplement "<lib> = <version> and patterns-glibc-hwcaps-x86_64_v3", so require each
#   one if its library is installed. Each pins its library's exact version, so the two
#   update together. tools/recommends-drift reports new ones and soname bumps.
Requires:       (ModemManager-bash-completion if ModemManager)
Requires:       (NetworkManager-bluetooth if (NetworkManager and bluez))
Requires:       (NetworkManager-tui if NetworkManager)
Requires:       (btrfsprogs-bash-completion if btrfsprogs)
Requires:       (container-selinux if (podman or docker))
Requires:       (cpupower-bash-completion if cpupower)
Requires:       (firewalld-bash-completion if firewalld)
Requires:       (fwupd-bash-completion if fwupd)
Requires:       (grub2-snapper-plugin if grub2-x86_64-efi)
Requires:       (gsettings-backend-dconf if libgio-2_0-0)
Requires:       (gstreamer-plugin-pipewire if gstreamer)
Requires:       (libFLAC14-x86-64-v3 if libFLAC14)
Requires:       (libIex-3_5-34-x86-64-v3 if libIex-3_5-34)
Requires:       (libIlmThread-3_5-34-x86-64-v3 if libIlmThread-3_5-34)
Requires:       (libOpenEXR-3_5-34-x86-64-v3 if libOpenEXR-3_5-34)
Requires:       (libOpenEXRCore-3_5-34-x86-64-v3 if libOpenEXRCore-3_5-34)
Requires:       (libboost_thread1_92_0-x86-64-v3 if libboost_thread1_92_0)
Requires:       (libbrotlicommon1-x86-64-v3 if libbrotlicommon1)
Requires:       (libbrotlidec1-x86-64-v3 if libbrotlidec1)
Requires:       (libbrotlienc1-x86-64-v3 if libbrotlienc1)
Requires:       (libbz2-1-x86-64-v3 if libbz2-1)
Requires:       (libcodec2-1_2-x86-64-v3 if libcodec2-1_2)
Requires:       (libexiv2-28-x86-64-v3 if libexiv2-28)
Requires:       (libgcrypt20-x86-64-v3 if libgcrypt20)
Requires:       (libheif-dav1d if libheif1)
Requires:       (libheif-ffmpeg if libheif1)
Requires:       (libhogweed7-x86-64-v3 if libhogweed7)
Requires:       (libjpeg8-x86-64-v3 if libjpeg8)
Requires:       (libjxl0_13-x86-64-v3 if libjxl0_13)
Requires:       (liblz4-1-x86-64-v3 if liblz4-1)
Requires:       (liblzma5-x86-64-v3 if liblzma5)
Requires:       (liblzo2-2-x86-64-v3 if liblzo2-2)
Requires:       (libminizip1-x86-64-v3 if libminizip1)
Requires:       (libmp3lame0-x86-64-v3 if libmp3lame0)
Requires:       (libnettle9-x86-64-v3 if libnettle9)
Requires:       (libopenjp2-7-x86-64-v3 if libopenjp2-7)
Requires:       (libopenssl3-x86-64-v3 if libopenssl3)
Requires:       (libpng16-16-x86-64-v3 if libpng16-16)
Requires:       (libpython3_13-1_0-x86-64-v3 if libpython3_13-1_0)
Requires:       (libsqlite3-0-x86-64-v3 if libsqlite3-0)
Requires:       (libtalloc2-x86-64-v3 if libtalloc2)
Requires:       (libva-glx2 if libva2)
Requires:       (libvorbis0-x86-64-v3 if libvorbis0)
Requires:       (libvorbisenc2-x86-64-v3 if libvorbisenc2)
Requires:       (libvorbisfile3-x86-64-v3 if libvorbisfile3)
Requires:       (libxmlb2-x86-64-v3 if libxmlb2)
Requires:       (libz1-x86-64-v3 if libz1)
Requires:       (libzstd1-x86-64-v3 if libzstd1)
Requires:       (man-pages-posix if man-pages)
Requires:       (mbimcli-bash-completion if libmbim)
Requires:       (openconnect-bash-completion if openconnect)
Requires:       (powerprofilesctl-bash-completion if power-profiles-daemon)
Requires:       (python313-base-x86-64-v3 if python313-base)
Requires:       (python313-x86-64-v3 if python313)
Requires:       (qt6-translations if libQt6Core6)
Requires:       (qtkeychain-qt6-lang if libqt6keychain1)
Requires:       (sdbootutil-snapper if sdbootutil)
Requires:       (udisks2-bash-completion if udisks2)
Requires:       (wireplumber-bash-completion if wireplumber)
Requires:       (xorg-x11-fonts-core if xwayland)
Requires:       Mesa-libva
Requires:       Mesa-vulkan-anti-lag
Requires:       aaa_base
Requires:       acl
Requires:       alsa-ucm-conf
Requires:       attr
Requires:       audit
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
Requires:       dirmngr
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
Requires:       glibc-gconv-modules-extra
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
Requires:       lastlog2
Requires:       less
Requires:       libgamemode.so.0
Requires:       libgamemodeauto.so.0
Requires:       libinput-udev
Requires:       libnss_usrfiles2
Requires:       libtss2-rc0
Requires:       libtss2-tcti-device0
Requires:       libvulkan_intel
Requires:       libvulkan_nouveau
Requires:       libvulkan_radeon
Requires:       logrotate
Requires:       lsof
Requires:       man
Requires:       man-pages
Requires:       nano
Requires:       ncurses-utils
Requires:       ntfs-3g
Requires:       ntfsprogs
Requires:       openSUSE-build-key
Requires:       openSUSE-repos
Requires:       openssh-clients
Requires:       pam
Requires:       pam-config
Requires:       pam_pwquality
Requires:       parted
Requires:       pciutils
Requires:       pipewire
Requires:       pipewire-alsa
Requires:       pipewire-jack
Requires:       pipewire-pulseaudio
Requires:       policycoreutils
Requires:       power-profiles-daemon
Requires:       procps
Requires:       psmisc
Requires:       publicsuffix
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
Requires:       switcheroo-control
Requires:       system-user-bin
Requires:       system-user-daemon
Requires:       system-user-nobody
Requires:       systemd
Requires:       tar
Requires:       terminfo
Requires:       terminfo-base
Requires:       terminfo-iterm
Requires:       terminfo-screen
Requires:       timezone
Requires:       ucode-amd
Requires:       ucode-intel
Requires:       unzip
Requires:       update-bootloader
Requires:       upower
Requires:       usbutils
Requires:       util-linux
Requires:       varanus-secureboot
Requires:       varanus-settings
Requires:       vim
Requires:       vim-data
Requires:       which
Requires:       wireless-regdb
Requires:       wireplumber
Requires:       wtmpdb
Requires:       xfsprogs
Requires:       xz
Requires:       zypper
Requires:       zypper-needs-restarting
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
- Desktop essentials Tumbleweed only recommends: audio device profiles, power
  profiles, hybrid GPU switching, TPM2 support, log rotation, man pages
- The x86-64-v3 optimized builds of installed libraries

%prep
cp %{SOURCE0} .

%build

%install

%check
# Nothing to test: a metapackage installs only its license.

%files
%license LICENSE

%changelog
