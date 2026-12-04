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
Version:        0.1.0
Release:        0
Summary:        Varanus Linux gaming packages
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true. This
# package lives in :Gaming and pulls in what we build there; varanus-base (in :Core,
# which can't see :Gaming) keeps the essentials that come from Tumbleweed.
# - ananicy-cpp: auto nice daemon. varanus-settings' preset enables
#   ananicy-cpp.service. ananicy-cpp only requires the virtual "ananicy-rules", so
#   name the rule set we ship rather than leave the choice to the solver.
Requires:       ananicy-cpp
Requires:       ananicy-rules-cachyos
Requires:       varanus-base
BuildArch:      noarch

%description
Metapackage that hard-requires the gaming packages Varanus Linux builds itself,
on top of varanus-base:
- ananicy-cpp with the CachyOS rules, which renices and reprioritizes known
  processes (games, compilers, background services), started at boot

%prep
cp %{SOURCE0} .

%build

%install

%check
# Nothing to test: a metapackage installs only its license.

%files
%license LICENSE

%changelog
