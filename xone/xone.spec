#
# spec file for package xone
#
# Copyright (c) 2026 SUSE LLC and contributors
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
#
# All modifications and additions to the file contributed by third parties
# remain the property of their copyright owners, unless otherwise agreed
# upon. The license for this file, and modifications and additions to the
# file, is the same license as for the pristine package itself (unless the
# license for the pristine package is not an Open Source License, in which
# case the license is the MIT License). An "Open Source License" is a
# license that conforms to the Open Source Definition (Version 1.9)
# published by the Open Source Initiative.
#
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Copied from openSUSE:Factory/xone (decisions.md "KMPs for kernel-cachyos"). It keeps
# SUSE's header, so this file is GPL-2.0-or-later like the package, unlike our
# MIT-licensed specs. Changed: builds only xone-kmp-cachyos, and signs the modules
# (Factory's doesn't). The userspace package xone (modprobe config, dongle firmware)
# stays Tumbleweed's, so Version must equal Factory's.
#
# Factory baseline: revision 5. tools/kmp-sync syncs Factory's later revisions.
#
# Please submit bugfixes or comments via
# https://github.com/Nwyfre/Varanus-Linux/issues
#
# needssslcertforbuild


Name:           xone
Version:        0.5.8
Release:        0
Summary:        Driver for Xbox One and Xbox Series X|S controllers
License:        GPL-2.0-or-later
Group:          System/Kernel
URL:            https://github.com/dlundqvist/xone
# Same tarball as Factory's (sha256 checked 2026-12-09).
#!RemoteAsset: sha256:f1905d5046ce79b94df0501045008203c4ae4ce6f43dbcf8bd04d7c944bf420e
Source0:        https://github.com/dlundqvist/xone/archive/refs/tags/v%{version}.tar.gz
Source1:        preamble
BuildRequires:  kernel-cachyos-devel
BuildRequires:  kernel-macros
BuildRequires:  pesign-obs-integration
%kernel_module_package -n %{name} -p %{_sourcedir}/preamble cachyos

%description
Linux kernel driver for Xbox One and Xbox Series X|S accessories.
it serves as a modern replacement for xpad, aiming to be
compatible with Microsoft's Game Input Protocol (GIP).

%prep
%autosetup -p1
set -- *
mkdir source
mv "$@" source/
mkdir obj

%build
for flavor in %{flavors_to_build}; do
	rm -Rf "obj/$flavor"
	cp -r source "obj/$flavor"
	# kernel's make install is picky about flags changing/being the same between %%build and %%install
	%make_build -C %{kernel_source $flavor} modules M="$PWD/obj/$flavor" KCFLAGS="-DDEBUG"
done

%install
export INSTALL_MOD_PATH="%{buildroot}"
export INSTALL_MOD_DIR=updates
for flavor in %{flavors_to_build}; do
	%make_build -C %{kernel_source $flavor} modules_install M="$PWD/obj/$flavor" KCFLAGS="-DDEBUG"
done

# Signed on OBS with the project cert that kernel-cachyos trusts.
export BRP_PESIGN_FILES='*.ko'

# No %%files for the main package, so only xone-kmp-cachyos is built.

%changelog
