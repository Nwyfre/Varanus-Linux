#
# spec file for package varanus-obs-probe
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#
# Throwaway OBS probe for kernel-cachyos (docs/research/kernel-cachyos.md). Checks:
# 1. scmsync fetches a 270 MB #!RemoteAsset server-side and the .asc verifies.
# 2. "# needssslcertforbuild" + BRP_PESIGN_FILES gets a .ko signed by the project cert.
# Project/package metas and steps: tests/obs-probe/README.md. Not a real package.

# needssslcertforbuild

%define cachy_tag cachyos-7.3.7-2
Name:           varanus-obs-probe
Version:        7.3.7.2
Release:        0
Summary:        OBS probe for remote assets and module signing
License:        GPL-2.0-only
URL:            https://github.com/CachyOS/linux
#!RemoteAsset: sha256:48ac022acf159c0c0d6ef9a79868e6fefde20eaa78b02efd372d64607c6f8d86
Source0:        https://github.com/CachyOS/linux/releases/download/%{cachy_tag}/%{cachy_tag}.tar.gz
#!RemoteAsset: sha256:76e7959f5c4f6bbe5878d7a4686f9d70b30385c6d3998798af0c6927dd4ff03a
Source1:        https://github.com/CachyOS/linux/releases/download/%{cachy_tag}/%{cachy_tag}.tar.gz.asc
Source2:        cachyos.keyring
BuildRequires:  gpg2
BuildRequires:  kernel-default-devel
BuildRequires:  pesign-obs-integration

%description
Throwaway probe for the Varanus kernel-cachyos package. It verifies the
CachyOS release tarball signature and ships one test kernel module signed
by the OBS project certificate.

%prep
%setup -q -c -T
gpg --dearmor < %{SOURCE2} > cachyos.gpg
gpgv --keyring ./cachyos.gpg %{SOURCE1} %{SOURCE0}
echo "probe: tarball $(stat -c %%s %{SOURCE0}) bytes, first entry $(tar -tzf %{SOURCE0} | sed -n 1p)"
echo "probe: project cert: $(test -e %{_sourcedir}/_projectcert.crt && openssl x509 -noout -subject -in %{_sourcedir}/_projectcert.crt || echo none)"
mkdir hello
cat > hello/hello.c <<'EOF'
#include <linux/module.h>
static int __init hello_init(void) { pr_info("hello\n"); return 0; }
static void __exit hello_exit(void) { }
module_init(hello_init);
module_exit(hello_exit);
MODULE_LICENSE("GPL");
EOF
echo 'obj-m := hello.o' > hello/Makefile

%build
%make_build -C %{_prefix}/src/linux-obj/%{_target_cpu}/default M=$PWD/hello modules

%install
install -D -m 0644 hello/hello.ko %{buildroot}%{_libexecdir}/%{name}/hello.ko
export BRP_PESIGN_FILES='%{_libexecdir}/%{name}/hello.ko'

%files
%{_libexecdir}/%{name}

%changelog
