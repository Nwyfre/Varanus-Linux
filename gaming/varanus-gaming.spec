#
# spec file for package varanus-gaming
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-gaming
Version:        0.5.0
Release:        0
Summary:        Varanus Linux gaming packages
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
Requires:       (ananicy-cpp if varanus-needs-x86-64-v3-cpu)
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true. spec-cleaner
# sorts the list below, so the reasons are collected here.
# Built in :Gaming (varanus-base in :Core keeps the essentials from Tumbleweed):
# - ananicy-cpp: auto nice daemon; varanus-settings' preset enables ananicy-cpp.service.
#   It only requires the virtual "ananicy-rules", so name the rule set we ship.
#   It's built as RPM arch x86_64_v3, so it comes in only through the marker
#   varanus-needs-x86-64-v3-cpu: on a CPU below x86-64-v3 zypper then names the marker
#   (decisions.md "CPU check"; docs/research/cpu-check.md).
# - Bottles: Wine prefix manager (decisions.md "Gaming package set").
# - game-devices-udev: controller udev rules that add to steam-devices (21 more devices,
#   joystick classification for 8BitDo pads); docs/research/game-devices-udev.md.
# Built in :Kernel, only where kernel-cachyos is installed (decisions.md "KMP install"),
# so Tumbleweed users of patterns-varanus aren't moved to our kernel; they come along
# whenever kernel-cachyos is installed, before or after this package (docs/research/kmp.md):
# - xpadneo-kmp-cachyos, xone-kmp-cachyos: Xbox controller drivers (Bluetooth; wireless
#   dongle and wired). Each KMP requires Tumbleweed's userspace package at its version.
#   Naming the KMPs matters: Tumbleweed's xpadneo requires an unversioned xpadneo-kmp,
#   which xpadneo-kmp-default (and so kernel-default) could satisfy.
# From Tumbleweed (decisions.md "Gaming package set"); steam and wine-mono come from
# the Non-OSS repo:
# - steam pulls in the 32-bit Vulkan driver matching each installed 64-bit one.
#   steam-devices (udev rules giving the logged-in user access to controllers' hidraw
#   nodes, for Steam Input) only has "Supplements: steam", which onlyRequires ignores,
#   so it is required here (docs/research/game-devices-udev.md).
#   ProtonPlus installs GE-Proton/proton-cachyos (no Proton RPM).
#   Heroic is left out while Tumbleweed's heroic-games-launcher can't be installed
#   (needs libwoff2dec.so.1.0.2, 2026-12-05).
# - wine-staging requires wine-staging-32bit. These are Recommends upstream, promoted
#   because Windows programs break without them: wine-gecko and wine-mono (Wine's
#   Internet Explorer and .NET replacements); selinux-policy-targeted-gaming
#   (Tumbleweed's SELinux policy changes for Wine, Proton, Lutris and Bottles,
#   en.opensuse.org/Portal:SELinux/Common_issues; Varanus keeps SELinux enforcing);
#   Mesa-libGL1/EGL1, libpulse0 and pipewire-alsa -32bit (wine-staging-32bit's
#   Recommends; 32-bit games need them for OpenGL and sound, and pipewire-alsa-32bit
#   covers alsa-plugins-32bit's role).
# - 32-bit GPU parts that nothing pulls with Recommends off (decisions.md "GPU drivers"):
#   steam only pairs the radeon and intel 32-bit Vulkan drivers with the 64-bit ones, not
#   NVK (varanus-base requires libvulkan_nouveau), and Mesa-vulkan-anti-lag-32bit is
#   libvulkan_radeon-32bit's Recommends.
# - Lutris's Recommends (docs/research/gaming-recommends.md): ca-certificates-steamtricks
#   links /etc/ssl/certs/ca-certificates.crt, the CA path proprietary binaries expect;
#   the AppIndicator typelib gives Lutris its tray icon on Wayland.
# - Tools: gamescope, mangohud (64- and 32-bit), vkbasalt (64-bit only in Tumbleweed),
#   goverlay with vkSumi (its Recommends; without it GOverlay offers to download the
#   layer into ~/.local), and lact. varanus-settings' preset enables lactd.service; users must be
#   in the "lact" group to change GPU settings.
Requires:       (selinux-policy-targeted-gaming if selinux-policy-targeted)
Requires:       (typelib-1_0-AppIndicator3-0_1 or typelib-1_0-AyatanaAppIndicator3-0_1)
Requires:       (xone-kmp-cachyos if kernel-cachyos)
Requires:       (xpadneo-kmp-cachyos if kernel-cachyos)
Requires:       Bottles
Requires:       Mesa-libEGL1-32bit
Requires:       Mesa-libGL1-32bit
Requires:       Mesa-vulkan-anti-lag-32bit
Requires:       ProtonPlus
Requires:       ananicy-rules-cachyos
Requires:       ca-certificates-steamtricks
Requires:       game-devices-udev
Requires:       gamescope
Requires:       goverlay
Requires:       lact
Requires:       libpulse0-32bit
Requires:       libvulkan_nouveau-32bit
Requires:       lutris
Requires:       mangohud
Requires:       mangohud-32bit
Requires:       pipewire-alsa-32bit
Requires:       protontricks
Requires:       steam
Requires:       steam-devices
Requires:       varanus-base
Requires:       varanus-needs-x86-64-v3-cpu
Requires:       vkSumi
Requires:       vkbasalt
Requires:       wine-gecko
Requires:       wine-mono
Requires:       wine-staging
Requires:       winetricks
BuildArch:      noarch

%description
Metapackage that hard-requires the gaming packages Varanus Linux builds itself,
on top of varanus-base:
- ananicy-cpp with the CachyOS rules, which renices and reprioritizes known
  processes (games, compilers, background services), started at boot
- Bottles, a Wine prefix manager
- game-devices-udev, udev rules that give the logged-in user access to more game
  controllers and VR devices
- with kernel-cachyos, the xpadneo and xone Xbox controller drivers built for it

and the gaming software that Tumbleweed ships: Steam (with its controller udev
rules), Lutris, ProtonPlus, Wine
(staging, with Gecko, Mono and the 32-bit libraries games need), winetricks,
protontricks, gamescope, MangoHud, vkBasalt, GOverlay (with vkSumi) and LACT,
plus the 32-bit NVK Vulkan driver and AMD anti-lag layer.

%prep
cp %{SOURCE0} .

%build

%install

%check
# Nothing to test: a metapackage installs only its license.

%files
%license LICENSE

%changelog
