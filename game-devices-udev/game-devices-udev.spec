#
# spec file for package game-devices-udev
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           game-devices-udev
Version:        1.1
Release:        0
Summary:        Udev rules for game controllers and VR devices
License:        MIT
URL:            https://codeberg.org/fabiscafe/game-devices-udev
Source0:        %{name}-%{version}.tar.zst
BuildRequires:  meson >= 1.0
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(udev)
BuildArch:      noarch

%description
Udev rules that give the user of the active local session access to game
controllers, VR headsets and flight sticks: their hidraw and USB device nodes (needed
by Steam Input, SDL's HIDAPI drivers and browser-based configuration tools), plus
joystick classification for pads the kernel misdetects (for example several 8BitDo
models). It complements steam-devices; see
docs/research/game-devices-udev.md in the Varanus Linux repository.

The Stadia firmware-flashing rules are left out: they grant access to every USB
device from NXP and ARM mbed and every Freescale hidraw device.

%prep
%autosetup -p1
# Drop the Stadia "Controller Update" section (whole-vendor 1fc9, 0d28 and 15a2
# grants). The Stadia controller's own rules (18d1:9400) above it stay.
sed -i '/^# Google Stadia Controller Update/,$d' src/google-gdu.rules

%build
# meson's prefix is /usr, so the rules land in /usr/lib/udev/rules.d (%%{_udevrulesdir}).
%meson
%meson_build

%install
%meson_install

%check
# The flashing grants must be gone and the controller rule must remain. (udevadm
# verify can't run here: the build root's udev-mini fails with a symbol lookup
# error, 2026-12-05.)
! grep -E 'idVendor}=="(1fc9|0d28|15a2)"' %{buildroot}%{_udevrulesdir}/*.rules
grep -q '18d1' %{buildroot}%{_udevrulesdir}/71-google-gdu.rules

# No %%post/%%postun: %%udev_rules_update expands to ":" on Tumbleweed (2026-12-05),
# because udev reloads changed rules files on its own.

%files
%license LICENSE
%doc README.md NEWS.md
%{_udevrulesdir}/71-*-gdu.rules
%{_udevrulesdir}/71-uinput-dev-early-creation.rules

%changelog
