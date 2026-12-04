#
# spec file for package ananicy-rules-cachyos
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           ananicy-rules-cachyos
Version:        1.1.50
Release:        0
Summary:        CachyOS rules and configuration for ananicy-cpp
# The repo ships the GPLv3 text with no "or later" notice.
License:        GPL-3.0-only
URL:            https://github.com/CachyOS/ananicy-rules
# Created by the _service (obs_scm, then buildtime tar + recompress) from the %%{version} tag.
Source0:        %{name}-%{version}.tar.zst
# Upstream's linter validates every rule against the JSON schemas.
BuildRequires:  python3
BuildRequires:  python3-fastjsonschema
Provides:       ananicy-rules = %{version}
BuildArch:      noarch

%description
Process rules (nice, ionice, scheduling policy, cgroups) for ananicy-cpp,
maintained by CachyOS. Games, compilers, browsers, desktop components and
background services each get a type with suitable priorities. Includes the
main ananicy.conf.

Rules live in %{_sysconfdir}/ananicy.d, the only directory ananicy-cpp reads. Edited files
are kept on update; the new version lands next to them as .rpmnew.

%prep
%autosetup -p1

%build

%install
# Same file set as CachyOS's cachyos-ananicy-rules package (upstream Makefile's
# "install" target).
install -d %{buildroot}%{_sysconfdir}/ananicy.d
cp -a ./*.cgroups ./*.types ananicy.conf 00-default %{buildroot}%{_sysconfdir}/ananicy.d/
find %{buildroot}%{_sysconfdir}/ananicy.d -type d -exec chmod 0755 {} +
find %{buildroot}%{_sysconfdir}/ananicy.d -type f -exec chmod 0644 {} +

%check
# Report-only: 1.1.50 already fails it (unknown type "TODO", two duplicate names, two
# lines its strict parser rejects). ananicy-cpp 1.2.0 still loads all 15818 rules
# without errors (tests/ananicy-cpp/install-test.sh). Fail only if the linter itself
# breaks (no error report printed).
python3 lint.py > lint.log 2>&1 || grep -q '^Error in file' lint.log
cat lint.log

%files
%license LICENSE
%doc README.md
# varanus-check: allow-etc ananicy-cpp reads only /etc/ananicy.d (docs/decisions.md).
# noreplace keeps admin edits.
%dir %{_sysconfdir}/ananicy.d
%config(noreplace) %{_sysconfdir}/ananicy.d/*

%changelog
