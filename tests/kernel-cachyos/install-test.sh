#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test kernel-cachyos RPMs as Varanus would (Requires only), then build a KMP
# against the installed kernel-cachyos-devel with SUSE's macros and check that its
# ksym() Requires resolve against the installed kernel. Finally remove the kernel.
# Runs in a throwaway Tumbleweed container, with the RPMs from tools/local-build:
#   docker run --rm -v "$PWD/build-out/kernel-cachyos:/rpms:ro" \
#     -v "$PWD/tests/kernel-cachyos:/t:ro" opensuse/tumbleweed bash /t/install-test.sh
# Results: docs/research/kernel-cachyos.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0
# kernel-cachyos has Requires(pre): varanus-cpu-check, which comes from :Core.
zypper -n -q ar -f "${CORE_REPO:-https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/}" varanus-core
zypper -n -q --gpg-auto-import-keys ref >/dev/null

echo "== install (--no-recommends, as solver.onlyRequires)"
rpms=(/rpms/kernel-cachyos-[0-9]*.x86_64.rpm /rpms/kernel-cachyos-devel-*.x86_64.rpm)
zypper -n --no-gpg-checks in --no-recommends "${rpms[@]}" > /tmp/install.log 2>&1 \
  && ok "zypper install" || { bad "zypper install"; tail -30 /tmp/install.log; exit 1; }
grep -iE "warning|error|failed" /tmp/install.log | grep -v "^Retrieving" | sed 's/^/    log: /'
uname_r=$(rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p')
m=/usr/lib/modules/$uname_r
echo "== kernel $uname_r"
echo "  dracut/bootloader pulled in: $(rpm -q dracut perl-Bootloader update-bootloader systemd-boot 2>&1 | tr '\n' ' ')"
[ -s "$m/modules.dep" ] && ok "depmod ran (modules.dep)" || bad "no modules.dep"
for x in vmlinuz System.map config sysctl.conf; do
  [ -e "/boot/$x-$uname_r" ] && ok "/boot/$x-$uname_r -> $(readlink "/boot/$x-$uname_r")" || bad "/boot/$x-$uname_r missing"
done
# In a container the scriptlet skips dracut (kernel-default gets no initrd here either,
# checked 2026-12-05), so run it by hand for this kernel's module tree.
if [ -e "/boot/initrd-$uname_r" ]; then
  ok "initrd from scriptlet: $(stat -c %s "/boot/initrd-$uname_r") bytes"
elif dracut -q --no-hostonly --kver "$uname_r" /tmp/initrd.img 2>/tmp/dracut.log; then
  ok "dracut by hand: $(stat -c %s /tmp/initrd.img) bytes, $(lsinitrd /tmp/initrd.img | grep -c '\.ko') modules"
else
  bad "dracut"; tail -5 /tmp/dracut.log
fi
for k in ntsync zram btrfs; do
  f=$(modinfo -k "$uname_r" -n "$k" 2>/dev/null)
  [ -n "$f" ] && ok "modinfo $k: $f" || bad "modinfo $k"
done
[ "$(readlink /usr/src/linux-obj/x86_64/cachyos)" = "../../linux-$uname_r" ] \
  && ok "linux-obj/x86_64/cachyos link" || bad "linux-obj link: $(readlink /usr/src/linux-obj/x86_64/cachyos)"
grep -q '^CONFIG_LSM=".*selinux' "$m/config" && ok "config: LSM has selinux" || bad "LSM"

echo "== KMP build against kernel-cachyos-devel (kernel-macros)"
zypper -n -q in --no-recommends rpm-build kernel-macros >/dev/null || bad "install rpm-build"
top=$(mktemp -d); mkdir -p "$top/SOURCES" "$top/SPECS" /tmp/hello-1.0
cat > /tmp/hello-1.0/hello.c <<'EOF'
#include <linux/module.h>
static int __init hello_init(void) { pr_info("hello\n"); return 0; }
static void __exit hello_exit(void) { }
module_init(hello_init); module_exit(hello_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("KMP test");
EOF
echo 'obj-m := hello.o' > /tmp/hello-1.0/Makefile
tar -C /tmp -czf "$top/SOURCES/hello-1.0.tar.gz" hello-1.0
cat > "$top/SPECS/hello.spec" <<'EOF'
Name:           hello
Version:        1.0
Release:        0
Summary:        KMP test against kernel-cachyos
License:        GPL-2.0-only
Source0:        hello-1.0.tar.gz
BuildRequires:  kernel-cachyos-devel
BuildRequires:  kernel-macros
%kernel_module_package cachyos
%description
KMP test.
%prep
%setup -q
%build
for flavor in %flavors_to_build; do
  mkdir -p obj/$flavor; cp hello.c Makefile obj/$flavor
  make -C %{kernel_source $flavor} modules M=$PWD/obj/$flavor
done
%install
export INSTALL_MOD_PATH=%{buildroot}
export INSTALL_MOD_DIR=%{kernel_module_package_moddir}
for flavor in %flavors_to_build; do
  make -C %{kernel_source $flavor} modules_install M=$PWD/obj/$flavor
done
EOF
if rpmbuild -bb --define "_topdir $top" "$top/SPECS/hello.spec" > "$top/log" 2>&1; then
  for kmp in "$top"/RPMS/x86_64/hello-kmp-cachyos-*.rpm; do [[ $kmp == *debug* ]] || break; done
  ok "built $(basename "$kmp")"
  f=$(rpm -qpl "$kmp" | grep '\.ko')
  echo "    file: $f"
  echo "    requires: $(rpm -qp --requires "$kmp" | grep -c '^ksym(cachyos:') ksym(cachyos:...), $(rpm -qp --requires "$kmp" | grep -v -e '^ksym' -e rpmlib | tr '\n' ' ')"
  echo "    supplements: $(rpm -qp --supplements "$kmp" | tr '\n' ' ')"
  rpm -i --test "$kmp" && ok "KMP ksym() Requires resolve against installed kernel-cachyos" || bad "KMP deps"
  zypper -n --no-gpg-checks in --no-recommends "$kmp" >/dev/null 2>&1 && ok "KMP installed" || bad "KMP install"
  [ "$(modinfo -k "$uname_r" -F vermagic hello | cut -d' ' -f1)" = "$uname_r" ] && ok "modinfo -k finds hello" || bad "modinfo hello"
  zypper -n rm hello-kmp-cachyos >/dev/null 2>&1
else
  bad "KMP build"; tail -25 "$top/log" | sed 's/^/    /'
fi

echo "== remove kernel"
zypper -n rm kernel-cachyos-devel kernel-cachyos > /tmp/remove.log 2>&1 && ok "zypper rm" || { bad "zypper rm"; tail -20 /tmp/remove.log; }
left=$(find /boot "$m" -maxdepth 1 -name "*$uname_r*" 2>/dev/null | tr '\n' ' ')
[ -z "$left" ] && ok "nothing left in /boot or $m" || bad "left behind: $left ($(find "$m" 2>/dev/null | head -5 | tr '\n' ' '))"
echo "== $fails failure(s)"
exit $((fails > 0))
