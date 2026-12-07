#!/bin/bash
# SPDX-License-Identifier: MIT
# When do rpm file triggers on /usr/lib/modules run, relative to the kernel's bootloader
# refresh (bootloader_entry -> grub2-mkconfig -> grub2-check-default), under zypper?
# dracut, grub2-mkconfig and grub2-check-default are replaced by loggers, so no initrd or
# grub.cfg is really built; the order of the log lines is the result.
# Runs in a throwaway container (no systemd needed):
#   docker run --rm -v "$PWD/tests/boot-default:/t:ro" -v "$PWD/build-out/obs-kernel:/k:ro" \
#     opensuse/tumbleweed bash /t/trigger-order.sh
# Results: docs/research/boot-default.md
# shellcheck disable=SC2016  # stub bodies are single-quoted on purpose: they expand when run
set -u
LOG=/var/log/order.log
q() { "$@" >/dev/null 2>&1 || echo "  (failed: $*)"; }
q zypper -n -q in --no-recommends rpm-build update-bootloader grub2 dracut suse-module-tools \
  suse-module-tools-scriptlets
rpm -q --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' rpm libzypp zypper update-bootloader \
  suse-module-tools-scriptlets grub2

# Bootloader setup as on an installed classic-GRUB system.
[ -f /etc/fstab ] || echo "/dev/sda2 / btrfs defaults 0 0" >/etc/fstab
echo 'LOADER_TYPE="grub2"' >/etc/sysconfig/bootloader
mkdir -p /boot/grub2
logger_stub() {   # logger_stub PATH NAME [extra shell]
  mv "$1" "$1.real" 2>/dev/null
  printf '#!/bin/sh\necho "%s $*" >>%s\n%s\nexit 0\n' \
    "$2" "$LOG" "${3:-}" >"$1"
  chmod 755 "$1"
}
logger_stub /usr/sbin/grub2-mkconfig mkconfig '/usr/sbin/grub2-check-default'
logger_stub /usr/sbin/grub2-check-default check-default
# dracut -f INITRD KREL: just create the initrd so the kernel's %post goes on to the bootloader.
logger_stub /usr/bin/dracut dracut 'for a; do case $a in /boot/initrd-*) : >"$a";; esac; done'

# Probe package: file triggers on the kernel's module tree, plus %posttrans.
mkdir -p /root/rpmbuild/SPECS
cat >/root/rpmbuild/SPECS/probe.spec <<EOF
Name: probe
Version: 1
Release: 0
Summary: trigger probe
License: MIT
BuildArch: noarch
%description
probe
%files
%transfiletriggerin -- /usr/lib/modules
echo "TRANSFILETRIGGERIN \$(ls /usr/lib/modules | tr '\n' ' ')" >>$LOG
%transfiletriggerpostun -- /usr/lib/modules
echo "TRANSFILETRIGGERPOSTUN \$(ls /usr/lib/modules | tr '\n' ' ')" >>$LOG
%filetriggerin -- /usr/lib/modules
echo "FILETRIGGERIN (per package)" >>$LOG
%filetriggerpostun -- /usr/lib/modules
echo "FILETRIGGERPOSTUN (per package)" >>$LOG
EOF
rpmbuild --quiet --define "_topdir /root/rpmbuild" -bb /root/rpmbuild/SPECS/probe.spec
q rpm -i /root/rpmbuild/RPMS/noarch/probe-1-0.noarch.rpm

run() {   # run CASE zypper-args...
  local c=$1; shift
  : >$LOG
  zypper -n --no-gpg-checks "$@" >/tmp/z.log 2>&1 || { echo "[$c] zypper failed:"; tail -5 /tmp/z.log; }
  echo "[$c]"
  grep -v '^$' $LOG | sed 's/^/    /'
}
cachy=$(ls /k/kernel-cachyos-[0-9]*.x86_64.rpm)
run "install kernel-default"                   in --no-recommends kernel-default
run "install kernel-cachyos + htop (one zypper run)" in --no-recommends "$cachy" htop
run "remove kernel-cachyos"                    rm kernel-cachyos
run "remove kernel-default + htop (one zypper run)" rm kernel-default htop
