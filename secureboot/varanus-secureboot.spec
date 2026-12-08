#
# spec file for package varanus-secureboot
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-secureboot
Version:        0.3.0
Release:        0
Summary:        Secure Boot MOK enrollment helper and default boot kernel for Varanus Linux
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
Source1:        varanus-secureboot
Source2:        varanus-secureboot-check.service
Source3:        varanus-secureboot-notify.path
Source4:        varanus-secureboot-notify.service
Source5:        80-varanus-secureboot.preset
Source6:        80-varanus-secureboot-user.preset
Source7:        varanus-secureboot-default.service
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(systemd)
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# - notify-send (libnotify-tools): the user unit runs it. A file dependency, since
#   rpmlint reads a "lib" package name as a library dependency.
# - mokutil: queues and checks the certificates.
# - openssl: shows each certificate's subject.
# - update-bootloader: sets the default boot entry (grub2-set-default for GRUB;
#   sdbootutil, which systemd-boot and grub2-bls systems already have, for those).
# - findmnt (util-linux-systemd): tells a snapshot boot and a rollback from a manual
#   pick. btrfs (btrfsprogs) is used when present; without it a read-only / tells
#   a snapshot boot.
Requires:       %{_bindir}/findmnt
Requires:       %{_bindir}/notify-send
Requires:       mokutil
Requires:       openssl
Requires:       systemd
Requires:       update-bootloader
BuildArch:      noarch

%description
Kernels and kernel modules built on the openSUSE Build Service are signed with
the build project's certificate, which the kernel package installs in
%{_sysconfdir}/uefi/certs. Under Secure Boot, shim boots such a kernel only
after that certificate is enrolled in the Machine Owner Key list (MOK).

- varanus-secureboot (run with sudo) queues every certificate that isn't
  enrolled yet, protected by a one-time password, and explains the MOK
  management screen that finishes the enrollment on the next boot. It works
  when root has no password, unlike the kernel's own enrollment scriptlet.
- At boot, and whenever a package adds a certificate, a system service checks
  for certificates that need enrolling. A user unit then shows a desktop
  notification in each graphical session (any freedesktop notification server).
- At boot and after kernel installs and removals, a system service sets GRUB's
  default entry to the newest kernel of the preferred flavor: kernel-cachyos
  until the user boots another flavor from the boot menu. While Secure Boot
  can't boot that kernel because its certificate isn't enrolled, the default
  is the newest kernel-default instead. Needs GRUB_DEFAULT=saved.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0755 %{SOURCE1} %{buildroot}%{_bindir}/varanus-secureboot
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_unitdir}/varanus-secureboot-check.service
install -Dpm 0644 %{SOURCE7} %{buildroot}%{_unitdir}/varanus-secureboot-default.service
install -Dpm 0644 %{SOURCE3} %{buildroot}%{_userunitdir}/varanus-secureboot-notify.path
install -Dpm 0644 %{SOURCE4} %{buildroot}%{_userunitdir}/varanus-secureboot-notify.service
install -Dpm 0644 %{SOURCE5} %{buildroot}%{_presetdir}/80-varanus-secureboot.preset
install -Dpm 0644 %{SOURCE6} %{buildroot}%{_userpresetdir}/80-varanus-secureboot.preset

%check
bash -n %{buildroot}%{_bindir}/varanus-secureboot
%{buildroot}%{_bindir}/varanus-secureboot --help >/dev/null

%pre
%service_add_pre varanus-secureboot-check.service varanus-secureboot-default.service
%systemd_user_pre varanus-secureboot-notify.path varanus-secureboot-notify.service

%post
%service_add_post varanus-secureboot-check.service varanus-secureboot-default.service
%systemd_user_post varanus-secureboot-notify.path varanus-secureboot-notify.service

%preun
%service_del_preun varanus-secureboot-check.service varanus-secureboot-default.service
%systemd_user_preun varanus-secureboot-notify.path varanus-secureboot-notify.service

%postun
%service_del_postun_without_restart varanus-secureboot-check.service varanus-secureboot-default.service
%systemd_user_postun varanus-secureboot-notify.path varanus-secureboot-notify.service
if [ "$1" -eq 0 ]; then
  rm -rf /run/varanus-secureboot %{_sharedstatedir}/varanus-secureboot
fi

%transfiletriggerin -- %{_sysconfdir}/uefi/certs
# Re-check when a kernel or KMP adds a certificate, so a running session gets its
# notification without waiting for the next boot. Runs once per transaction, after
# every %%post, so the kernel's own enrollment attempt has already run.
if [ -d /run/systemd/system ]; then
  systemctl start --no-block varanus-secureboot-check.service >/dev/null 2>&1 || :
fi

%transfiletriggerpostun -- %{_sysconfdir}/uefi/certs
# A certificate was removed: the flag may no longer apply.
if [ -d /run/systemd/system ]; then
  systemctl start --no-block varanus-secureboot-check.service >/dev/null 2>&1 || :
fi

%transfiletriggerin -- %{_prefix}/lib/modules
# A kernel was installed: point the default entry at the newest kernel of the
# preferred flavor. Runs after the kernel's own grub.cfg refresh (and its
# grub2-check-default) and after %%posttrans (docs/research/boot-default.md).
if [ -d /run/systemd/system ]; then
  systemctl start --no-block varanus-secureboot-default.service >/dev/null 2>&1 || :
fi

%transfiletriggerpostun -- %{_prefix}/lib/modules
# A kernel was removed: its entry may have been the default.
if [ -d /run/systemd/system ]; then
  systemctl start --no-block varanus-secureboot-default.service >/dev/null 2>&1 || :
fi

%files
%license LICENSE
%{_bindir}/varanus-secureboot
%{_unitdir}/varanus-secureboot-check.service
%{_unitdir}/varanus-secureboot-default.service
%{_userunitdir}/varanus-secureboot-notify.path
%{_userunitdir}/varanus-secureboot-notify.service
%{_presetdir}/80-varanus-secureboot.preset
%{_userpresetdir}/80-varanus-secureboot.preset

%changelog
