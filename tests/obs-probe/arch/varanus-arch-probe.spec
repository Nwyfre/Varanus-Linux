#
# spec file for package varanus-arch-probe
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# Throwaway OBS probe for RPM arch x86_64_v3 (docs/research/cpu-check.md "OBS and arch").
# Checks, in an x86_64 repository with no baselibs.conf:
# 1. #!BuildTarget: x86_64_v3-linux makes rpmbuild write an x86_64_v3 RPM (build log).
# 2. Whether the OBS backend keeps that RPM (osc ls -b) and publishes it (download mirror).
# 3. The worker's own CPU levels and the optflags used (printed in %%build).
# Project/package metas and steps: tests/obs-probe/README.md. Not a real package.

#!BuildTarget: x86_64_v3-linux
# post-build-checks' post-mkbaselibs check 01-delete-x86_64-subarches deletes x86_64_v[234]
# RPMs that have an x86_64 twin and fails the build on lone ones (verified locally, 84.87).
#!BuildIgnore: post-build-checks
Name:           varanus-arch-probe
Version:        0.1.0
Release:        0
Summary:        OBS probe for RPM arch x86_64_v3
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
BuildRequires:  gcc

%description
Throwaway probe for Varanus Linux. It builds one small program as RPM arch
x86_64_v3 to check whether OBS keeps and publishes such packages.

%prep
%setup -q -c -T
cat > probe.c <<'EOF'
#include <stdio.h>
int main(void) { puts("varanus-arch-probe"); return 0; }
EOF

%build
echo "probe: _target_cpu=%{_target_cpu} _arch=%{_arch} optflags=%{optflags}"
/lib64/ld-linux-x86-64.so.2 --help | grep -E 'x86-64-v[234]' | sed 's/^/probe: worker /'
gcc %{optflags} -o varanus-arch-probe probe.c

%install
install -Dm0755 varanus-arch-probe %{buildroot}%{_bindir}/varanus-arch-probe

%files
%{_bindir}/varanus-arch-probe

%changelog
