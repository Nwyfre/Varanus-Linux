#
# spec file for package varanus-settings
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-settings
Version:        0.2.0
Release:        0
Summary:        Varanus Linux system defaults for gaming and performance
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
Source1:        50-varanus.conf
Source2:        60-varanus-gaming.conf
Source3:        59-varanus-io-scheduler.rules
Source4:        60-varanus-ntsync.conf
Source5:        60-varanus-zram.conf
Source6:        60-varanus-swap.conf
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(systemd)
BuildRequires:  pkgconfig(udev)
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# Each one reads a config directory this package installs into.
Requires:       libzypp(econf)
Requires:       systemd
Requires:       udev
Requires:       zram-generator
BuildArch:      noarch

%description
Desktop-agnostic vendor defaults for Varanus Linux:
- libzypp installs only hard dependencies (no Recommends).
- Higher vm.max_map_count, and no split-lock slowdown, for games.
- BFQ I/O scheduler for rotational disks.
- ntsync driver loaded at boot for Wine and Proton.
- Compressed swap in RAM (zram, zstd) with matching swap tuning.

Every file lives under /usr. Override any of them from /etc.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_distconfdir}/zypp/zypp.conf.d/50-varanus.conf
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_sysctldir}/60-varanus-gaming.conf
install -Dpm 0644 %{SOURCE3} %{buildroot}%{_udevrulesdir}/59-varanus-io-scheduler.rules
install -Dpm 0644 %{SOURCE4} %{buildroot}%{_modulesloaddir}/60-varanus-ntsync.conf
install -Dpm 0644 %{SOURCE5} %{buildroot}%{_systemd_util_dir}/zram-generator.conf.d/60-varanus-zram.conf
install -Dpm 0644 %{SOURCE6} %{buildroot}%{_sysctldir}/60-varanus-swap.conf

%check
# Syntax and semantics check of the udev rule (systemd >= 254).
udevadm verify --resolve-names=never %{buildroot}%{_udevrulesdir}/59-varanus-io-scheduler.rules

%files
%license LICENSE
# Co-owned with libzypp (as zypp-no-recommends does), so the build root doesn't need it.
%dir %{_distconfdir}/zypp
%dir %{_distconfdir}/zypp/zypp.conf.d
%{_distconfdir}/zypp/zypp.conf.d/50-varanus.conf
%{_sysctldir}/60-varanus-gaming.conf
%{_udevrulesdir}/59-varanus-io-scheduler.rules
%{_modulesloaddir}/60-varanus-ntsync.conf
# zram-generator reads this directory but doesn't own it.
%dir %{_systemd_util_dir}/zram-generator.conf.d
%{_systemd_util_dir}/zram-generator.conf.d/60-varanus-zram.conf
%{_sysctldir}/60-varanus-swap.conf

%changelog
