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
Version:        0.3.0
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
Requires:       gamemode
Requires:       libgamemode.so.0
Requires:       libgamemodeauto.so.0
Requires:       pipewire
Requires:       pipewire-alsa
Requires:       pipewire-pulseaudio
Requires:       scx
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

%prep
cp %{SOURCE0} .

%build

%install

%check
# Nothing to test: a metapackage installs only its license.

%files
%license LICENSE

%changelog
