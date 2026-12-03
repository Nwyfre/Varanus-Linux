#
# spec file for package @NAME@
#
# Copyright (c) @YEAR@ Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           @NAME@
Version:        @VERSION@
Release:        0
Summary:        @SUMMARY@
License:        @SPDX_EXPRESSION@
URL:            @URL@
Source0:        %{name}-%{version}.tar.zst
# BuildArch: noarch for config-only packages
BuildArch:      noarch
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
Requires:       @REQUIRES@

%description
@DESCRIPTION@

%prep
%autosetup -p1

%build

%install

%check

%files
%license LICENSE

%changelog
