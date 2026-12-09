#
# spec file for package kernel-cachyos
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#
# CachyOS kernel (pre-patched CachyOS/linux release tarball + linux-cachyos config) built
# with GCC for Tumbleweed, as flavor "cachyos": SUSE kernel scriptlets, multiversion,
# ksym()/kmod() provides and a devel tree the SUSE KMP macros accept.
# Background: docs/research/kernel-cachyos.md, docs/decisions.md "Kernel".
# Bumps: cachy_tag/kver/cachy_rel and the two #!RemoteAsset digests (from the GitHub
# release API), plus config.cachyos (the bump Action does this).
#
# needssslcertforbuild

%define cachy_tag cachyos-7.3.8-1
# Kernel version (make kernelrelease without LOCALVERSION) and CachyOS tag release.
%define kver 7.3.8
%define cachy_rel 1
%define flavor cachyos
# Release bookkeeping, same scheme as SUSE's kernel-spec-macros (own implementation):
# OBS sets Release to <checkin>.<rebuild>. The kernel release string uses only the
# checkin count (source_rel, set after Release: below), so a rebuild of the same sources
# keeps its uname and Obsoletes the earlier rebuilds instead of being installed next to
# them (multiversion).
%define obsolete_rebuilds() %{lua: local s, b = rpm.expand("%{release}"):match("^(.*)%.([0-9]+)$"); if b then for i = 1, tonumber(b) - 1 do print("Obsoletes: " .. rpm.expand("%{1}") .. " = " .. rpm.expand("%{version}") .. "-" .. s .. "." .. i .. string.char(10)) end end}
# kernelrelease as the SUSE scriptlets want it (without flavor); uname = with flavor.
%define kernelrelease %{kver}-%{source_rel}
%define uname %{kernelrelease}-%{flavor}
%define modules_dir %{_prefix}/lib/modules/%{uname}
%define devel_dir %{_prefix}/src/linux-%{uname}
# x86-64 microarchitecture level: from the OBS repository name (obs-project rules),
# v3 outside OBS.
%if "%{?_repository}" == "x86_64_v4"
%define march_level 4
%else
%define march_level 3
%endif
# Short id (first 8 hex of the SHA1 fingerprint) of the OBS project certificate, as
# SUSE's kernel uses: the scriptlets enroll /etc/uefi/certs/<id>.crt via mokutil.
%global certs %(test -e %{_sourcedir}/_projectcert.crt && openssl x509 -in %{_sourcedir}/_projectcert.crt -noout -fingerprint -sha1 | sed -rn 's/^.*Fingerprint=//; s/://g; s/^(.{8}).*/\\1/p')
# Debug info would be several GB; vmlinux.xz keeps the symbol table (ksym provides).
%global debug_package %{nil}
Name:           kernel-cachyos
Version:        %{kver}.%{cachy_rel}
Release:        0
%global source_rel %{lua: print((rpm.expand("%{release}"):gsub("%.[0-9]+$", "")))}
Summary:        CachyOS kernel built for Varanus Linux
License:        GPL-2.0-only
Group:          System/Kernel
URL:            https://github.com/CachyOS/linux-cachyos
#!RemoteAsset: sha256:4e144ec0e94322a50a2fb8d68febef8dd3c940eee5ee2250e2e4f83bcfcf138d
Source0:        https://github.com/CachyOS/linux/releases/download/%{cachy_tag}/%{cachy_tag}.tar.gz
#!RemoteAsset: sha256:2b0930f9d2db161fdb8a0e46634b36663e4c4f75e1d080bbbd8c84e431a4e97b
Source1:        https://github.com/CachyOS/linux/releases/download/%{cachy_tag}/%{cachy_tag}.tar.gz.asc
# Peter Jung E8B9AA39F054E30E8290D492C3C4820857F654FE, Eric Naim E18447AC260021D31F3FF6C4C8A2A4774B8B63C4
Source2:        cachyos.keyring
Source3:        config.cachyos
Source4:        config.varanus
Source5:        apply-config.sh
Source6:        sysctl.conf
Source99:       %{name}-rpmlintrc
Patch1:         0001-Add-ksym-provides-tool.patch
Patch2:         0002-depmod-Handle-installing-modules-under-a-prefix.patch
# Secure Boot lockdown (integrity) as in Tumbleweed, from kernel-source's patches.suse
Patch3:         0003-security-lockdown-expose-a-hook-to-lock-the-kernel-down.patch
Patch4:         0004-lockdown-fix-kernel-lockdown-enforcement-issue-when-secure.patch
Patch5:         0005-efi-Add-an-EFI_SECURE_BOOT-flag-to-indicate-secure-boot-mode.patch
Patch6:         0006-efi-Lock-down-the-kernel-if-booted-in-secure-boot-mode.patch
Patch7:         0007-efi-Lock-down-the-kernel-at-the-integrity-level-if-b.patch
# BORE scheduler from CachyOS's kernel-patches, as linux-cachyos-bore (config.varanus: SCHED_BORE)
Patch8:         0008-sched-bore-cachy.patch
BuildRequires:  bc
BuildRequires:  bison
BuildRequires:  clang
BuildRequires:  dwarves >= 1.22
BuildRequires:  elfutils
BuildRequires:  flex
BuildRequires:  gcc
BuildRequires:  gpg2
BuildRequires:  kmod
BuildRequires:  libdw-devel
BuildRequires:  libelf-devel
BuildRequires:  libopenssl-devel
BuildRequires:  make
BuildRequires:  modutils
BuildRequires:  openssl
BuildRequires:  perl
BuildRequires:  pesign-obs-integration
BuildRequires:  pkgconfig
BuildRequires:  python3-base
BuildRequires:  rust
BuildRequires:  rust-bindgen
BuildRequires:  rust-src
BuildRequires:  xz
BuildRequires:  zstd
# varanus-cpu-check is a Requires(pre) (below), which obs-build would install into the
# build root; the gate isn't needed there.
#!BuildIgnore:  varanus-cpu-check
# Kernel scriptlets (suse-kernel-rpm-scriptlets): depmod, initrd (dracut), bootloader,
# /boot links, MOK enrollment of the cert. kernel-default only Suggests dracut; Varanus
# ignores weak deps and a kernel without an initrd generator doesn't boot, so it's a
# hard Requires here.
Requires:       dracut
Requires:       suse-kernel-rpm-scriptlets
Requires:       suse-module-tools
Requires(post): distribution-release
Requires(post): dracut
Requires(post): kmod-zstd
Requires(post): modutils
Requires(post): suse-kernel-rpm-scriptlets
Requires(post): suse-module-tools
Requires(posttrans): suse-kernel-rpm-scriptlets
Requires(postun): suse-kernel-rpm-scriptlets
Requires(pre):  awk
Requires(pre):  coreutils
Requires(pre):  suse-kernel-rpm-scriptlets
# Built for x86-64-v3 (GENERIC_V3): refuses older CPUs before anything is installed
# (docs/decisions.md "CPU check").
Requires(pre):  varanus-cpu-check
Requires(preun): suse-kernel-rpm-scriptlets
# For stock Tumbleweed users; on Varanus firmware has to come from the base set.
Recommends:     kernel-firmware
Conflicts:      filesystem < 16
Provides:       multiversion(kernel)
Provides:       %{name}-%{kernelrelease}
ExclusiveArch:  %{x86_64}
# Ordering hints only (as kernel-default): whichever bootloader tool is installed runs first.
OrderWithRequires(post): perl-Bootloader
OrderWithRequires(post): systemd-boot
OrderWithRequires(post): udev
OrderWithRequires(post): update-bootloader
%obsolete_rebuilds %{name}

%description
The CachyOS kernel (scheduler, memory and performance patches from CachyOS)
with the BORE scheduler, built from the signed CachyOS/linux release with the
linux-cachyos config, as linux-cachyos-bore,
for x86-64-v%{march_level}. Varanus adaptations: SELinux in the LSM list,
module versioning, modules signed by the build service, zswap off by default.

%package devel
Summary:        Development files for building modules for kernel-cachyos
Group:          Development/Sources
Requires:       dwarves >= 1.22
Requires:       gcc
Requires:       kmod
Requires:       libelf-devel
Requires:       make
Requires:       perl
Requires:       pesign-obs-integration
Requires:       pkgconfig
Requires:       zstd
Requires(post): coreutils
Provides:       multiversion(kernel)
%obsolete_rebuilds %{name}-devel

%description devel
Kernel headers, configuration, Module.symvers and build tools for building
kernel modules (and KMPs) against the cachyos flavor of the kernel. It is
linked as %{_prefix}/src/linux-obj/x86_64/cachyos, where the SUSE KMP macros
look for kernel flavors.

%prep
gpg --dearmor < %{SOURCE2} > %{_builddir}/cachyos.gpg
gpgv --keyring %{_builddir}/cachyos.gpg %{SOURCE1} %{SOURCE0}
%autosetup -p1 -n %{cachy_tag}
# Built-in trusted certificate for module signature checks: the OBS project cert
# (no private key; OBS signs after the build). Outside OBS, make generates a throwaway key.
sigkey=
if [ -e %{_sourcedir}/_projectcert.crt ]; then
  cp %{_sourcedir}/_projectcert.crt certs/varanus-obs.pem
  sigkey=certs/varanus-obs.pem
fi
bash %{SOURCE5} . %{SOURCE3} %{SOURCE4} -%{source_rel}-%{flavor} %{march_level} $sigkey
krel=$(make -s kernelrelease)
if [ "$krel" != "%{uname}" ]; then
  echo "kernel release mismatch: $krel != %{uname}" >&2
  exit 1
fi

%build
export KBUILD_BUILD_USER=varanus KBUILD_BUILD_HOST=buildhost
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
  KBUILD_BUILD_TIMESTAMP=$(LC_ALL=C date -u -d "@$SOURCE_DATE_EPOCH")
  export KBUILD_BUILD_TIMESTAMP
fi
%make_build all

%install
# brp-strip would drop vmlinux's symbol table, which the ksym provides come from.
export STRIP_KEEP_SYMTAB='*/vmlinux*'
moddir=%{buildroot}%{modules_dir}

# Modules: with patch 0002, MODLIB is /usr/lib/modules (kmod's module_directory).
# Uncompressed and unsigned here; on OBS pesign-obs-integration signs, then compresses.
make %{?_smp_mflags} INSTALL_MOD_PATH=%{buildroot} INSTALL_MOD_STRIP=1 DEPMOD=true modules_install
test -d "$moddir/kernel"
rm -f "$moddir/build" "$moddir/source"

install -m 0644 arch/x86/boot/bzImage "$moddir/vmlinuz"
install -m 0644 System.map "$moddir/System.map"
install -m 0644 .config "$moddir/config"
install -m 0644 %{SOURCE6} "$moddir/sysctl.conf"
gzip -n -9 -c Module.symvers > "$moddir/symvers.gz"
objcopy --strip-debug vmlinux vmlinux.stripped
xz -T0 -c vmlinux.stripped > "$moddir/vmlinux.xz"
rm vmlinux.stripped

# Fail on unresolved symbols, then drop depmod's output: the scriptlets regenerate it.
# /usr/sbin isn't in the build user's PATH; pipefail so a failing depmod fails here.
set -o pipefail
%{_sbindir}/depmod -F System.map -b %{buildroot} -ae %{uname} 2>&1 | tee depmod.log
set +o pipefail
if grep -q 'needs unknown symbol' depmod.log; then
  exit 1
fi
# make's own lists (order, builtin*) are packaged; depmod's output is %%ghost.
: > main.files
for f in "$moddir"/modules.*; do
  n=${f##*/}
  if [[ $n =~ ^modules\.(order|builtin|builtin\.modinfo|builtin\.ranges)$ ]]; then
    echo "%{modules_dir}/$n" >> main.files
  else
    rm "$f"
    echo "%%ghost %%attr(0644,root,root) %{modules_dir}/$n" >> main.files
  fi
done

# Certificate for MOK enrollment by the scriptlets (DER, named by its short id).
if [ -n "%{certs}" ]; then
  mkdir -p %{buildroot}%{_sysconfdir}/uefi/certs
  openssl x509 -in %{_sourcedir}/_projectcert.crt -outform DER \
    -out %{buildroot}%{_sysconfdir}/uefi/certs/%{certs}.crt
  # Owned like kernel-default does; OBS's check-filelist fails on unowned dirs.
  echo "%%dir %{_sysconfdir}/uefi" >> main.files
  echo "%%dir %{_sysconfdir}/uefi/certs" >> main.files
  echo "%{_sysconfdir}/uefi/certs/%{certs}.crt" >> main.files
fi

# /boot entries the scriptlets create (links into %%{modules_dir}, the initrd from
# dracut). Packaged as %%ghost so rpm owns them and removes them with the kernel.
mkdir -p %{buildroot}/boot
for x in vmlinuz System.map config sysctl.conf; do
  ln -s ..%{modules_dir}/$x %{buildroot}/boot/$x-%{uname}
done
ln -s vmlinuz-%{uname} %{buildroot}/boot/vmlinuz
ln -s initrd-%{uname} %{buildroot}/boot/initrd
touch %{buildroot}/boot/initrd-%{uname}

# Signing on OBS: the EFI image (Secure Boot) and every module.
export BRP_PESIGN_FILES="%{modules_dir}/vmlinuz *.ko"
export BRP_PESIGN_COMPRESS_MODULE=zstd

# Devel tree for external modules, built in-tree so one directory serves as both
# source and object tree. Selection follows SUSE's kernel-devel rules (Kconfig/Kbuild/
# Makefiles, include/, scripts/, arch include/scripts/tools), x86 only, plus the
# generated files kbuild needs for M= builds.
dd=%{buildroot}%{devel_dir}
mkdir -p "$dd"
{
  find . -path ./arch -prune -o -path ./Documentation -prune -o -path ./tools -prune -o \
    -type f \( -name 'Kconfig*' -o -name 'Kbuild*' -o -name 'Makefile*' \) -print
  find arch/x86 -type f \( -name 'Kconfig*' -o -name 'Kbuild*' -o -name 'Makefile*' -o -name '*.lds' \) -print
  find include scripts arch/x86/include arch/x86/tools -type f ! -name '*.o' ! -name '.*.cmd' -print
  for f in .config Module.symvers arch/x86/kernel/asm-offsets.s arch/x86/kernel/macros.s \
           tools/objtool/objtool tools/bpf/resolve_btfids/resolve_btfids; do
    [ -e "$f" ] && echo "$f"
  done
  find rust -maxdepth 1 -type f \( -name '*.rmeta' -o -name '*.so' \) -print 2>/dev/null
  find rust -type f -name 'generated_*.rs' -print 2>/dev/null
} | sort -u | tar -cf - --no-recursion -T - | tar -xf - -C "$dd"
# Tidy the copy (rpmlint): kconfig's empty include/config/<OPTION> stamps only track
# in-tree rebuilds (M= builds reach them through $(wildcard ...)); no .gitignore files;
# real interpreter paths instead of /usr/bin/env; +x exactly on files with a shebang;
# stripped host tools.
find "$dd/include/config" -type f -empty -delete
find "$dd" -name .gitignore -delete
find "$dd" -type f -print0 | while IFS= read -r -d '' f; do
  case "$(head -c 4 "$f" | od -An -c | tr -d ' ')" in
    177ELF)
      if [ -x "$f" ]; then strip --strip-unneeded "$f"; fi ;;
    \#!*)
      sed -i -E '1s@^#! ?%{_bindir}/env (-S )?(python3|perl|bash|sh|gawk|awk)\b@#!%{_bindir}/\2@' "$f"
      sed -i -E '1s@^#!%{_bindir}/(bash|sh)\b@#!/bin/\1@' "$f"
      chmod 0755 "$f" ;;
    *)
      chmod 0644 "$f" ;;
  esac
done
# Relative links, so find-provides.ksyms finds build/scripts/mod/ksym-provides in the buildroot.
ln -s ../../../src/linux-%{uname} "$moddir/build"
ln -s ../../../src/linux-%{uname} "$moddir/source"
mkdir -p %{buildroot}%{_prefix}/src/linux-obj/x86_64
ln -s ../../linux-%{uname} %{buildroot}%{_prefix}/src/linux-obj/x86_64/%{flavor}

%check
# The devel tree must build an external module the way a KMP does (M= against it).
mkdir -p %{_builddir}/hello
cat > %{_builddir}/hello/hello.c <<'EOF'
#include <linux/module.h>
static int __init hello_init(void) { pr_info("hello\n"); return 0; }
static void __exit hello_exit(void) { }
module_init(hello_init);
module_exit(hello_exit);
MODULE_LICENSE("GPL");
EOF
echo 'obj-m := hello.o' > %{_builddir}/hello/Makefile
%make_build -C %{buildroot}%{devel_dir} M=%{_builddir}/hello modules
test "$(%{_sbindir}/modinfo -F vermagic %{_builddir}/hello/hello.ko | cut -d' ' -f1)" = "%{uname}"
%{_sbindir}/modprobe --dump-modversions %{_builddir}/hello/hello.ko | grep -q '_printk'

%pre
%{_prefix}/lib/module-init-tools/kernel-scriptlets/rpm-pre --name "%{name}" \
  --version "%{version}" --release "%{release}" --kernelrelease "%{kernelrelease}" \
  --image vmlinuz --flavor "%{flavor}" --variant "" --usrmerged 1 --certs "%{certs}" "$@"

%post
%{_prefix}/lib/module-init-tools/kernel-scriptlets/rpm-post --name "%{name}" \
  --version "%{version}" --release "%{release}" --kernelrelease "%{kernelrelease}" \
  --image vmlinuz --flavor "%{flavor}" --variant "" --usrmerged 1 --certs "%{certs}" "$@"

%preun
%{_prefix}/lib/module-init-tools/kernel-scriptlets/rpm-preun --name "%{name}" \
  --version "%{version}" --release "%{release}" --kernelrelease "%{kernelrelease}" \
  --image vmlinuz --flavor "%{flavor}" --variant "" --usrmerged 1 --certs "%{certs}" "$@"

%postun
%{_prefix}/lib/module-init-tools/kernel-scriptlets/rpm-postun --name "%{name}" \
  --version "%{version}" --release "%{release}" --kernelrelease "%{kernelrelease}" \
  --image vmlinuz --flavor "%{flavor}" --variant "" --usrmerged 1 --certs "%{certs}" "$@"

%posttrans
%{_prefix}/lib/module-init-tools/kernel-scriptlets/rpm-posttrans --name "%{name}" \
  --version "%{version}" --release "%{release}" --kernelrelease "%{kernelrelease}" \
  --image vmlinuz --flavor "%{flavor}" --variant "" --usrmerged 1 --certs "%{certs}" "$@"

%post devel
# Point the flavor's KMP build link at this (newest installed) devel tree, as kernel-default-devel.
ln -sfn ../../linux-%{uname} %{_prefix}/src/linux-obj/x86_64/%{flavor}

%files -f main.files
# varanus-check: allow-etc suse-kernel-rpm-scriptlets read the MOK cert only from /etc/uefi/certs
%dir %{modules_dir}
%{modules_dir}/kernel
%{modules_dir}/vmlinuz
%{modules_dir}/System.map
%{modules_dir}/config
%{modules_dir}/sysctl.conf
%{modules_dir}/symvers.gz
%{modules_dir}/vmlinux.xz
%ghost /boot/vmlinuz
%ghost /boot/initrd
%ghost /boot/vmlinuz-%{uname}
%ghost /boot/System.map-%{uname}
%ghost /boot/config-%{uname}
%ghost /boot/sysctl.conf-%{uname}
%ghost %attr(0600,root,root) /boot/initrd-%{uname}

%files devel
# Owned here too: otherwise removing the kernel before devel leaves the empty directory.
%dir %{modules_dir}
%{modules_dir}/build
%{modules_dir}/source
%{devel_dir}
%dir %{_prefix}/src/linux-obj
%dir %{_prefix}/src/linux-obj/x86_64
%ghost %{_prefix}/src/linux-obj/x86_64/%{flavor}

%changelog
