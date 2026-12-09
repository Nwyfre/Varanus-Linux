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
Version:        0.5.0
Release:        0
Summary:        Varanus Linux essential packages
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true and installs
# no patterns, so this package is what keeps the essentials installed
# (docs/decisions.md "Patterns and recommends").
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
Requires:       Mesa-libva
Requires:       Mesa-vulkan-anti-lag
Requires:       gamemode
Requires:       intel-media-driver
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
Requires:       libgamemode.so.0
Requires:       libgamemodeauto.so.0
Requires:       libinput-udev
Requires:       libvulkan_intel
Requires:       libvulkan_nouveau
Requires:       libvulkan_radeon
Requires:       pipewire
Requires:       pipewire-alsa
Requires:       pipewire-pulseaudio
Requires:       scx
Requires:       sof-firmware
Requires:       ucode-amd
Requires:       ucode-intel
Requires:       varanus-secureboot
Requires:       varanus-settings
Requires:       wireplumber
BuildArch:      noarch

%description
Metapackage that hard-requires what every Varanus Linux system needs, since
Varanus ignores Recommends and installs no patterns:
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
