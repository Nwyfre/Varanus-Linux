#
# spec file for package varanus-nvidia
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-nvidia
Version:        0.1.0
Release:        0
Summary:        Varanus Linux NVIDIA driver packages
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
# varanus-check: allow-encumbered only Requires NVIDIA's packages from NVIDIA's repo; builds nothing from them
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true. spec-cleaner
# sorts the list below, so the reasons are collected here (decisions.md "KMP install").
# From NVIDIA's repo (download.nvidia.com/opensuse/tumbleweed/), which the first-boot
# helper adds; the KMP versions must match it (docs/research/kmp.md):
# - nvidia-video-G07: the driver's userspace; requires nvidia-gl-G07 (OpenGL, Vulkan,
#   DLSS/NGX, NVML) and nvidia-common-G07 at its version. Steam adds the -32bit parts.
# - nvidia-compute-G07: NVENC (libnvidia-encode, for Steam Remote Play and recording),
#   NVDEC (libnvcuvid) and CUDA (libcuda, PhysX). nvidia-video-G07 doesn't pull it.
# - nvidia-compute-utils-G07: nvidia-smi.
# - nvidia-open-driver-G07-signed-kmp-meta: makes nvidia-common-G07 require the open
#   kernel module at the userspace's version. On stock Tumbleweed it picks -kmp-default.
# From Tumbleweed:
# - switcheroo-control: nvidia-video-G07's only Recommends; Plasma uses it to start
#   programs on the discrete GPU of hybrid-graphics laptops.
# Built in :Kernel, only where kernel-cachyos is installed, so Tumbleweed users aren't
# moved to our kernel; it satisfies the -kmp-meta's "nvidia-open-driver-G07-signed-kmp":
# - nvidia-open-driver-G07-signed-kmp-cachyos
Requires:       (nvidia-open-driver-G07-signed-kmp-cachyos if kernel-cachyos)
Requires:       nvidia-compute-G07
Requires:       nvidia-compute-utils-G07
Requires:       nvidia-open-driver-G07-signed-kmp-meta
Requires:       nvidia-video-G07
Requires:       switcheroo-control
BuildArch:      noarch

%description
Metapackage that hard-requires the NVIDIA G07 driver for Varanus Linux: the
userspace from NVIDIA's repository (OpenGL, Vulkan, DLSS, NVENC, NVDEC and
CUDA, with nvidia-smi), switcheroo-control for hybrid-graphics laptops,
and the open kernel module, built for kernel-cachyos when that kernel
is installed. NVIDIA's repository must be enabled to install it.

%prep
cp %{SOURCE0} .

%build

%install

%check
# Nothing to test: a metapackage installs only its license.

%files
%license LICENSE

%changelog
