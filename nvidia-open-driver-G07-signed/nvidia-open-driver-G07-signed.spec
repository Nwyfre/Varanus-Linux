#
# spec file for package nvidia-open-driver-G07-signed
#
# Copyright (c) 2025 SUSE LLC and contributors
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
# SPDX-License-Identifier: GPL-2.0-only AND MIT
#
# Copied from openSUSE:Factory/nvidia-open-driver-G07-signed (decisions.md "KMPs for
# kernel-cachyos"). It keeps SUSE's header, so this file has the package's license,
# unlike our MIT-licensed specs. Changed: builds only the non-CUDA
# nvidia-open-driver-G07-signed-kmp-cachyos. Dropped: the cuda flavor (_multibuild,
# linux-7.4.patch, which Factory applies only to it), aarch64, the -devel, -check and
# nv-prefer-signed-open-driver-G07 subpackages. NVIDIA's userspace (nvidia-common-G07
# and its -kmp-meta) comes from NVIDIA's repo at the same version, so Version must
# equal Factory's.
#
# Factory baseline: revision 28. tools/kmp-sync syncs Factory's later revisions.
#
# Please submit bugfixes or comments via
# https://github.com/Nwyfre/Varanus-Linux/issues
#
# needssslcertforbuild


# Used by preamble.
%define mykind gfx
%define otherkind cuda
Name:           nvidia-open-driver-G07-signed
Version:        620.85.02
Release:        0
Summary:        NVIDIA open kernel module driver for GeForce 16 series (GTX 16xx) and newer
License:        GPL-2.0-only AND MIT
Group:          System/Kernel
URL:            https://github.com/NVIDIA/open-gpu-kernel-modules/
# Same tarball as Factory's open-gpu-kernel-modules-620.85.02.tar.gz (sha256 checked 2026-12-09).
#!RemoteAsset: sha256:afdbd06c129d83834caee49d9764ac8fe0afb2dd07e6030db776ef18befaad58
Source0:        https://github.com/NVIDIA/open-gpu-kernel-modules/archive/refs/tags/%{version}.tar.gz
Source1:        my-find-supplements
# Empty in Factory: the PCI ID hardware Supplements live in NVIDIA's
# nvidia-open-driver-G07-signed-kmp-meta (boo#1246010).
Source2:        pci_ids-%{version}
Source3:        kmp-filelist
Source7:        preamble
Source11:       pesign-copy-sources
Source12:       pesign-spec-macros
Source15:       kmp-trigger.sh
Source17:       kmp-post.sh
Patch0:         fix-objtool-warnings.patch
BuildRequires:  gcc-c++
BuildRequires:  kernel-cachyos-devel
BuildRequires:  kernel-macros
BuildRequires:  perl-Bootloader
BuildRequires:  pesign-obs-integration
BuildRequires:  zstd
ExclusiveArch:  %{x86_64}

%if 0%{!?kmp_template_name:1}
%define kmp_template_name /usr/lib/rpm/kernel-module-subpackage
%endif
%if 0%{!?_builddir:1}
%define _builddir /home/abuild/rpmbuild/BUILD
%endif
%if 0%{!?_sourcedir:1}
%define _sourcedir /home/abuild/rpmbuild/SOURCES
%endif

# also get rid of multiversion (jsc#PED-12049)
%(sed -e '/^%%post\>/ r %_sourcedir/kmp-post.sh' %kmp_template_name | grep -v   -e ^Conflicts: -e "^Provides:[[:space:]]*multiversion.*" > %_builddir/nvidia-kmp-template)
%(echo "%triggerin -p /bin/bash -n %%{-n*}-kmp-%1 -- nvidia-common-G07 = %{version}"      >> %_builddir/nvidia-kmp-template)
%(cat %_sourcedir/kmp-trigger.sh                                                          >> %_builddir/nvidia-kmp-template)
# No -c: kernel-cachyos already ships and enrolls the project cert, so no -ueficert
# subpackage. The modules are still signed (BRP_PESIGN_FILES below).
%kernel_module_package -n %{name} -t %_builddir/nvidia-kmp-template -f %_sourcedir/kmp-filelist -p %_sourcedir/preamble cachyos

## create hardware supplements for manual builds
%{load:%{SOURCE12}}

# newer rpmbuilds attach the kernel version and the major part of release to %%pci_id_file of the __kmp_supplements script
# boo#1190210
# Factory takes this from kernel-syms' VERSION_RELEASE. kernel-cachyos' RPM version has a
# fourth field, so use the kernelrelease, as the KMP version does (7.3.8-1-cachyos -> 7.3.8_1).
%define kbuildver %(make -si -C /usr/src/linux-obj/%_target_cpu/cachyos kernelrelease 2>/dev/null | sed -r 's/-[^-]*$//; y/-/_/')

%description
This package provides the open-source NVIDIA kernel module driver
for GeForce 16 series (GTX 16xx) and newer GPUs, i.e. Turing GPU family
and newer (Turing, Ampere, Ada Lovelace, Hopper, Blackwell, ...).
This driver variant is meant to be used when using the GFX repository
below

  https://download.nvidia.com/suse/
  https://download.nvidia.com/opensuse/

for user-space driver installation.

%prep
%setup -q -n open-gpu-kernel-modules-%{version}
%patch -P 0 -p1

set -- *
mkdir source
mv "$@" source/
mkdir obj

pushd %_sourcedir
chmod 755 my-find-supplements*
# symlink the %%pci_id_file to the one, that rpmbuild generates, to enable my-find-supplement to succeed properly
# boo#1190210
ln -sv pci_ids-%{version} pci_ids-%{version}_k%{kbuildver}
popd

%build
# kernel was compiled using a different compiler
export CC=gcc
# no longer needed and never worked anyway (it was only a stub) [boo#1211892]
export NV_EXCLUDE_KERNEL_MODULES=nvidia-peermem
for flavor in %{flavors_to_build}; do
	rm -rf obj/$flavor
	cp -r source obj/$flavor
	pushd obj/$flavor
	export SYSOUT=/usr/src/linux-obj/%_target_cpu/$flavor
	KREL=$(make -sC $SYSOUT kernelrelease)
	export SYSSRC=$(realpath %{kernel_module_directory}/$KREL/source)
	make -k %{?_smp_mflags} modules DATE="date -d @${SOURCE_DATE_EPOCH:-$(date +%s)}" NV_BUILD_HOST=OBS HOSTNAME=OBS
	popd
done

%install
export BRP_PESIGN_FILES="*.ko"
export BRP_PESIGN_COMPRESS_MODULE=zstd
export INSTALL_MOD_PATH=%{buildroot}
# back to updates/ subdir (jsc#PED-12049)
export INSTALL_MOD_DIR=%{kernel_module_package_moddir}
for flavor in %{flavors_to_build}; do
	pushd obj/$flavor
	export SYSOUT=/usr/src/linux-obj/%_target_cpu/$flavor
	KREL=$(make -sC $SYSOUT kernelrelease)
	export SYSSRC=$(realpath %{kernel_module_directory}/$KREL/source)
	make -k modules_install
	popd
done

# No %%files for the main package, so only nvidia-open-driver-G07-signed-kmp-cachyos is built.

%changelog
