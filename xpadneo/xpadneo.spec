#
# spec file for package xpadneo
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
# SPDX-License-Identifier: GPL-2.0-only
#
# Copied from openSUSE:Factory/xpadneo (decisions.md "KMPs for kernel-cachyos"). It
# keeps SUSE's header, so this file is GPL-2.0-only like the package, unlike our
# MIT-licensed specs. Changed: builds only xpadneo-kmp-cachyos. The userspace package
# xpadneo (modprobe and udev config) stays Tumbleweed's, so Version must equal Factory's.
#
# Factory baseline: revision 4. tools/kmp-sync syncs Factory's later revisions.
#
# Please submit bugfixes or comments via
# https://github.com/Nwyfre/Varanus-Linux/issues
#
# needssslcertforbuild


Name:           xpadneo
Version:        0.10.5
Release:        0
Summary:        Driver for Xbox Wireless Controller
License:        GPL-2.0-only
URL:            https://github.com/atar-axis/xpadneo
# Same tarball as Factory's (sha256 checked 2026-12-09).
#!RemoteAsset: sha256:084c1ef57b4567c54cb4e4c01c9ae47b180c59a001457ad1e0ed574fdd09b59b
Source0:        https://github.com/atar-axis/xpadneo/archive/refs/tags/v%{version}.tar.gz
Source1:        preamble
BuildRequires:  kernel-cachyos-devel
BuildRequires:  kernel-macros
BuildRequires:  pesign-obs-integration
# No -c: kernel-cachyos already ships and enrolls the project cert, so no -ueficert
# subpackage. The modules are still signed (BRP_PESIGN_FILES below).
%kernel_module_package -n %{name} -p %{_sourcedir}/preamble cachyos

%description
Advanced Linux Driver for Xbox One Wireless Controller (shipped with Xbox One S)

%prep
%autosetup
set -- hid-xpadneo/*
mkdir source
mv "$@" source/
mkdir obj

%build
for flavor in %{flavors_to_build}; do
    rm -rf obj/$flavor
    cp -r source obj/$flavor
    make -C %{kernel_source $flavor} modules M=$PWD/obj/$flavor/src
done

%install
export INSTALL_MOD_PATH=%{buildroot}
export INSTALL_MOD_DIR=updates
for flavor in %{flavors_to_build}; do
    make -C %{kernel_source $flavor} modules_install M=$PWD/obj/$flavor/src
done

# The BRP_PESIGN_FILES variable must be set to a space separated list of
# directories or patterns matching files that need to be signed.
export BRP_PESIGN_FILES='*.ko'

# No %%files for the main package, so only xpadneo-kmp-cachyos is built.

%changelog
