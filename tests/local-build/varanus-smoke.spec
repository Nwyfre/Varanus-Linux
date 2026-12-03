#
# spec file for package varanus-smoke
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# Toolchain smoke test: `tools/local-build tests/local-build` must produce an
# RPM. Run it after `tools/tw --rebuild` or changes to tools/. Never shipped.
#

Name:           varanus-smoke
Version:        1
Release:        0
Summary:        Toolchain smoke test for Varanus Linux
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
BuildArch:      noarch

%description
Verifies that the local obs-build toolchain works. Not meant to be installed.

%prep

%build

%install
install -d %{buildroot}%{_datadir}/varanus-smoke
echo ok > %{buildroot}%{_datadir}/varanus-smoke/ok

%check
test "$(cat %{buildroot}%{_datadir}/varanus-smoke/ok)" = ok

%files
%{_datadir}/varanus-smoke

%changelog
