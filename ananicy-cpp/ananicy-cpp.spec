#
# spec file for package ananicy-cpp
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           ananicy-cpp
Version:        1.2.0
Release:        0
Summary:        Auto nice daemon that sets process priorities from rules
License:        GPL-3.0-or-later
URL:            https://gitlab.com/ananicy-cpp/ananicy-cpp
# Created by the _service (obs_scm, then buildtime tar + recompress) from the v%%{version} tag.
Source0:        %{name}-%{version}.tar.zst
# Upstream commit 77866526 (2026-08-18, after 1.2.0): missing <cstring>/<cstdint>
# includes that break the build with glibc >= 2.42 (Tumbleweed has 2.44).
Patch0:         ananicy-cpp-glibc-2.42-headers.patch
BuildRequires:  bpftool
BuildRequires:  clang
BuildRequires:  cmake
BuildRequires:  doctest-devel
BuildRequires:  gcc-c++
BuildRequires:  libbpf-devel
BuildRequires:  nlohmann_json-devel
BuildRequires:  pkgconfig
BuildRequires:  cmake(fmt)
BuildRequires:  cmake(spdlog)
BuildRequires:  pkgconfig(libelf)
BuildRequires:  pkgconfig(libpcre2-8)
BuildRequires:  pkgconfig(libsystemd)
BuildRequires:  pkgconfig(systemd)
BuildRequires:  pkgconfig(zlib)
# Needs at least one rules set in /etc/ananicy.d to do anything.
Requires:       ananicy-rules
%{?systemd_ordering}
%ifarch %{x86_64}
# Built with x86-64-v3 Optflags: refuses older CPUs before anything is installed
# (docs/decisions.md "CPU check"). obs-build would install Requires(pre) into the
# build root; the gate isn't needed there.
#!BuildIgnore:  varanus-cpu-check
Requires(pre):  varanus-cpu-check
%endif

%description
Ananicy-cpp watches new processes and applies nice, ionice, scheduling policy,
OOM score and cgroup settings to them from a set of rules, for example to give
games priority over background compilation. It is a C++ rewrite of Ananicy with
much lower CPU and memory use. Rules come from a separate package such as
ananicy-rules-cachyos.

%prep
%autosetup -p1

%build
# Same options as Arch's package (maintained by a CachyOS developer):
# - USE_EXTERNAL_*: use Tumbleweed's json/fmt/spdlog instead of downloading them
#   (CPM_USE_LOCAL_PACKAGES does the same for doctest in the tests); workers have no network.
# - USE_BPF_PROC_IMPL: learn about new processes from a BPF program instead of the
#   netlink proc connector. BPF_BUILD_LIBBPF=OFF uses the system libbpf.
# - ENABLE_REGEX_SUPPORT: rules can match process names by regex (pcre2).
# - VERSION: the tarball has no .git for upstream's git-describe fallback.
%cmake \
  -DUSE_EXTERNAL_JSON=ON \
  -DUSE_EXTERNAL_SPDLOG=ON \
  -DUSE_EXTERNAL_FMTLIB=ON \
  -DCPM_USE_LOCAL_PACKAGES=ON \
  -DENABLE_SYSTEMD=ON \
  -DUSE_BPF_PROC_IMPL=ON \
  -DBPF_BUILD_LIBBPF=OFF \
  -DENABLE_REGEX_SUPPORT=ON \
  -DENABLE_ANANICY_TESTS=ON \
  -DVERSION=%{version}
%cmake_build

%install
%cmake_install

%check
# Fedora's spec excludes "Process Info" too: it inspects processes the build
# sandbox doesn't have.
cd build
./src/tests/test-core
./src/tests/test-utility --test-case-exclude="Process Info"
./src/tests/test-cpuset
./src/tests/test-topology

%pre
%service_add_pre %{name}.service

%post
%service_add_post %{name}.service

%preun
%service_del_preun %{name}.service

%postun
%service_del_postun %{name}.service

%files
%license LICENSE
%doc README.md
%{_bindir}/ananicy-cpp
%{_unitdir}/%{name}.service

%changelog
