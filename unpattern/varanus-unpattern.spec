#
# spec file for package varanus-unpattern
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-unpattern
Version:        0.2.0
Release:        0
Summary:        Remove software patterns from a system moved to Varanus Linux
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
Source1:        varanus-unpattern
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# - varanus-settings: its zypp drop-in (solver.onlyRequires) is what stops removed
#   packages coming back once the patterns are gone (docs/decisions.md "Patterns
#   and recommends").
# - zypper, rpm: plan and remove the pattern packages.
# - awk (gawk), comm (coreutils): compare the unneeded lists. Tumbleweed's container
#   image has no awk.
Requires:       %{_bindir}/awk
Requires:       %{_bindir}/comm
Requires:       rpm
Requires:       varanus-settings
Requires:       zypper
BuildArch:      noarch

%description
Varanus Linux installs no software patterns: patterns bring removed packages
back when they are updated. varanus-unpattern is a one-time helper for systems
moved from Tumbleweed. Run with sudo, it shows which pattern packages it would
remove; with --apply it removes them and keeps everything they installed,
marked as installed by the user so that "zypper packages --unneeded" doesn't
offer it for removal. The package can be removed afterwards.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0755 %{SOURCE1} %{buildroot}%{_bindir}/varanus-unpattern

%check
bash -n %{buildroot}%{_bindir}/varanus-unpattern
%{buildroot}%{_bindir}/varanus-unpattern --help >/dev/null

%files
%license LICENSE
%{_bindir}/varanus-unpattern

%changelog
