#!/bin/bash
# SPDX-License-Identifier: MIT
# Do SUSE's KMP macros (%kernel_module_package, from kernel-macros) work with a kernel
# flavor that is not built from kernel-source? Simulates a "cachyos" flavor by cloning
# kernel-default-devel's obj tree with kernelrelease <ver>-cachyos, then builds a trivial
# KMP and inspects the result. Runs in a throwaway Tumbleweed container:
#   docker run --rm -v "$PWD/tests/kernel-cachyos:/t:ro" opensuse/tumbleweed bash /t/kmp-flavor.sh
# Results: docs/research/kernel-cachyos.md
set -euo pipefail
zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in rpm-build kernel-default-devel kernel-macros suse-kernel-rpm-scriptlets \
  kmod-compat bash-sh >/dev/null
echo "== $(rpm -q kernel-default-devel kernel-macros | tr '\n' ' ')"

# Fake flavor: same tree, release string ends in -cachyos instead of -default.
obj=$(echo /usr/src/linux-*-obj/x86_64/default); base=${obj%/default}
krel=$(make -si -C "$obj" ARCH=x86 kernelrelease); fkrel=${krel%-default}-cachyos
cp -a "$obj" "$base/cachyos"
sed -i "s|/default\$|/cachyos|" "$base/cachyos/Makefile"
echo "$fkrel" > "$base/cachyos/include/config/kernel.release"
sed -i "s|\"$krel\"|\"$fkrel\"|" "$base/cachyos/include/generated/utsrelease.h"
# make kernelrelease recomputes the string (scripts/setlocalversion) from LOCALVERSION,
# which SUSE sets to "-<release>-<flavor>" (quoted in .config, unquoted in auto.conf).
sed -i 's|^\(CONFIG_LOCALVERSION=.*\)-default|\1-cachyos|' \
  "$base/cachyos/.config" "$base/cachyos/include/config/auto.conf"
ln -s "../../${base#/usr/src/}/cachyos" /usr/src/linux-obj/x86_64/cachyos
echo "== fake flavor: $(make -si -C /usr/src/linux-obj/x86_64/cachyos ARCH=x86 kernelrelease)"

# Trivial KMP following the openSUSE KMP packaging guidelines.
top=$(mktemp -d); mkdir -p "$top/SOURCES" "$top/SPECS"
mkdir -p /tmp/hello-1.0
cat > /tmp/hello-1.0/hello.c <<'EOF'
#include <linux/module.h>
static int __init hello_init(void) { pr_info("hello\n"); return 0; }
static void __exit hello_exit(void) { }
module_init(hello_init); module_exit(hello_exit);
MODULE_LICENSE("GPL");
EOF
echo 'obj-m := hello.o' > /tmp/hello-1.0/Makefile
tar -C /tmp -czf "$top/SOURCES/hello-1.0.tar.gz" hello-1.0
cat > "$top/SPECS/hello.spec" <<'EOF'
Name:           hello
Version:        1.0
Release:        0
Summary:        KMP flavor test
License:        GPL-2.0-only
Source0:        hello-1.0.tar.gz
BuildRequires:  %kernel_module_package_buildreqs
%kernel_module_package
%description
KMP flavor test.
%prep
%setup -q
mkdir obj
%build
for flavor in %flavors_to_build; do
  rm -rf obj/$flavor; mkdir obj/$flavor; cp hello.c Makefile obj/$flavor
  make -C %{kernel_source $flavor} modules M=$PWD/obj/$flavor
done
%install
export INSTALL_MOD_PATH=%{buildroot}
export INSTALL_MOD_DIR=%{kernel_module_package_moddir}
for flavor in %flavors_to_build; do
  make -C %{kernel_source $flavor} modules_install M=$PWD/obj/$flavor
done
EOF

build() {  # $1 = case label
  rm -rf "$top/RPMS"
  if ! rpmbuild -bb --define "_topdir $top" --nodeps "$top/SPECS/hello.spec" >"$top/log" 2>&1; then
    echo "  [$1] -> BUILD FAILED"; tail -20 "$top/log" | sed 's/^/    /'; return
  fi
  for r in "$top"/RPMS/*/hello-kmp-*.rpm; do
    case $r in *-debuginfo-*) continue ;; esac
    n=$(rpm -qp --qf '%{NAME}-%{VERSION}' "$r")
    f=$(rpm -qpl "$r" | grep '\.ko')
    vm=$(rpm2cpio "$r" | (cd "$(mktemp -d)" && cpio -idm --quiet && modinfo -F vermagic ./"$f" | cut -d' ' -f1))
    ks=$(rpm -qp --requires "$r" | grep -c '^ksym(' || true)
    ksf=$(rpm -qp --requires "$r" | grep -o '^ksym([a-z]*:' | sort -u | tr '\n' ' ')
    echo "  [$1] $n -> file $f | vermagic $vm | $ks ksym requires ($ksf)"
    echo "      $(rpm -qp --enhances "$r" | tr '\n' ' ')| $(rpm -qp --supplements "$r" | tr '\n' ' ')"
  done
}
echo "== case A: default + cachyos devel trees installed"; build A
rm /usr/src/linux-obj/x86_64/default
echo "== case B: only the cachyos devel tree"; build B
