#!/bin/bash
# SPDX-License-Identifier: MIT
# Boot-test kernel-cachyos in a Tumbleweed VM (QEMU/KVM + OVMF): install the RPM as
# Varanus would (Requires only), reboot into it, and check it runs. With SECUREBOOT=1
# the VM has Secure Boot on (Microsoft keys); the kernel's %post queues the OBS cert
# with `mokutil --import --root-pw`, and the test drives MokManager over the QEMU
# monitor to enroll it. Runs on the host (QEMU only; Tumbleweed tooling runs in the guest).
# Inputs, all under build-out/:
#   obs-kernel/kernel-cachyos-*.rpm     tools/tw osc getbinaries (see signing-check.sh)
#   vm/tw-cloud.qcow2                   Tumbleweed Minimal-VM Cloud image (cloud-init)
#   vm/ovmf/ovmf-x86_64-{,ms-}4m-*.bin  copied out of Tumbleweed's qemu-ovmf-x86_64
# VM plumbing: tests/lib/vm.sh.
# KMPS=<dir>: also install the *-kmp-cachyos RPMs there (OBS builds, tools/tw osc getbinaries),
# then modprobe each of their modules after the reboot. A module whose hardware is
# missing fails init with "No such device" (ENODEV), which the kernel returns only after
# it accepted the signature; under lockdown an unsigned module fails with "Key was rejected".
# Usage: [SECUREBOOT=1] [EXTRA_CMDLINE=...] [KMPS=dir] tests/kernel-cachyos/vm-boot-test.sh
# Logs and screenshots: build-out/vm/run{,-sb}/. Results: docs/research/kernel-cachyos.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

RPMS=${RPMS:-build-out/obs-kernel}
PORT=${PORT:-2222}
SB=${SECUREBOOT:-0}
ROOTPW=varanus   # MOK password = root's (--root-pw); throwaway VM only
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
MOKPW=$ROOTPW
W=build-out/vm/run; [ "$SB" = 1 ] && W=build-out/vm/run-sb
rpm=$(ls "$RPMS"/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
kmps=()
if [ -n "${KMPS:-}" ]; then
  for f in "$KMPS"/*-kmp-cachyos-*.rpm; do [[ $f == *debug* ]] || kmps+=("$f"); done
  [ ${#kmps[@]} -gt 0 ] || { echo "no *-kmp-cachyos-*.rpm in $KMPS"; exit 1; }
fi
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

echo "== boot 1: stock Tumbleweed ($(basename "$BASE")), secure boot: $SB"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
echo "  kernel $(g uname -r) ($(g "rpm -qf /boot/vmlinuz-\$(uname -r)"))"
if [ "$SB" = 1 ]; then
  g "zypper -n -q in --no-recommends mokutil >/dev/null; echo root:$ROOTPW | chpasswd 2>/dev/null"
  grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "SecureBoot enabled" || bad "SB state: $(g mokutil --sb-state 2>&1)"
fi
if [ -n "${EXTRA_CMDLINE:-}" ]; then   # the kernel's %post regenerates grub.cfg
  g "sed -i 's|^GRUB_CMDLINE_LINUX_DEFAULT=\"|&$EXTRA_CMDLINE |' /etc/default/grub"
  echo "  extra kernel cmdline: $EXTRA_CMDLINE"
fi

# kernel-cachyos has Requires(pre): varanus-cpu-check, which comes from :Core.
g "zypper -n -q ar -f ${CORE_REPO:-https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/} varanus-core && zypper -n -q --gpg-auto-import-keys ref" >/dev/null 2>&1 \
  || { bad "add the :Core repository"; exit 1; }
inst=("$rpm" "${kmps[@]}")
echo "== install ${inst[*]##*/} (--no-recommends, as solver.onlyRequires)"
gput "${inst[@]}" || exit 1
g "zypper -n --no-gpg-checks in --no-recommends --auto-agree-with-licenses ${inst[*]/#*\//\/root\/}" > "$W/install.log" 2>&1 \
  && ok "zypper install" || { bad "zypper install"; tail -30 "$W/install.log"; exit 1; }
grep -iE "warning|error|fail" "$W/install.log" | grep -v NOKEY | sed 's/^/    log: /'
uname_r=$(g "rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p'")
g "test -s /boot/initrd-$uname_r" && ok "initrd built: $(g stat -c %s "/boot/initrd-$uname_r") bytes" || bad "no /boot/initrd-$uname_r"
[ "$(g readlink /boot/vmlinuz)" = "vmlinuz-$uname_r" ] && ok "/boot/vmlinuz -> vmlinuz-$uname_r" \
  || bad "/boot/vmlinuz -> $(g readlink /boot/vmlinuz)"
g "grep -q 'vmlinuz-$uname_r' /boot/grub2/grub.cfg" && ok "grub.cfg has $uname_r" || bad "grub.cfg lacks $uname_r"
if [ "$SB" = 1 ]; then
  g "mokutil --list-new 2>/dev/null | grep -q 'OBS Project'" && ok "%post queued the OBS cert (mokutil --list-new)" \
    || bad "cert not queued for MOK enrollment"
fi

echo "== boot 2: reboot with no bootloader changes"
if [ "$SB" = 1 ]; then reboot_vm mok; else reboot_vm; fi || exit 1
running=$(g uname -r)
[ "$running" = "$uname_r" ] && ok "booted $running by default" || bad "default boot is $running, not $uname_r"

if [ "$running" = "$uname_r" ]; then
  state=$(g systemctl is-system-running)
  [ "$state" = running ] && ok "system running" \
    || { bad "system state: $state"; g "systemctl --failed --no-legend" | sed 's/^/    /'; }
  echo "  cmdline: $(g cat /proc/cmdline)"
  [ "$(g cat /proc/sys/kernel/tainted)" = 0 ] && ok "not tainted" || bad "tainted: $(g cat /proc/sys/kernel/tainted)"
  echo "  lsm: $(g cat /sys/kernel/security/lsm)"
  # decisions.md "kernel-cachyos lockdown": integrity under Secure Boot, none otherwise
  lockdown=$(g cat /sys/kernel/security/lockdown 2>&1)
  want=none; [ "$SB" = 1 ] && want=integrity
  grep -q "\[$want\]" <<<"$lockdown" && ok "lockdown $want" || bad "lockdown: $lockdown (want $want)"
  # decisions.md "kernel-cachyos scheduler": BORE, on by default
  [ "$(g sysctl -n kernel.sched_bore 2>&1)" = 1 ] && ok "BORE on ($(g "journalctl -k -b -g 'BORE CPU' -o cat -q" | head -1))" \
    || bad "kernel.sched_bore: $(g sysctl -n kernel.sched_bore 2>&1)"
  grep -qx Enforcing <<<"$(g getenforce)" && ok "SELinux enforcing" || bad "SELinux: $(g getenforce 2>&1)"
  grep -qx vfat <<<"$(g findmnt -no FSTYPE /boot/efi)" && ok "/boot/efi mounted" || bad "/boot/efi not mounted"
  g "modprobe ntsync && lsmod | grep -q ntsync" && ok "modprobe ntsync (module from the root fs)" || bad "modprobe ntsync"
  if [ "$SB" = 1 ]; then
    grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "still SecureBoot enabled" || bad "SB off after enrollment"
    g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled in MOK" || bad "OBS cert not enrolled"
  fi
  # KMP modules last: out-of-tree modules set taint O, which the check above must not see.
  for kmp in "${kmps[@]}"; do
    name=$(basename "$kmp"); name=${name%%-[0-9]*}
    echo "== $name"
    for mod in $(g "rpm -ql $name | grep -E '\\.ko(\\.[a-z]+)?\$' | xargs -rn1 basename | sed 's/\\.ko.*//'"); do
      out=$(g "modprobe $mod 2>&1"); rc=$?
      if [ $rc = 0 ]; then
        t=$(g "cat /sys/module/${mod//-/_}/taint")
        [[ $t != *E* ]] && ok "modprobe $mod: loaded, signature accepted (taint '$t')" \
          || bad "modprobe $mod: loaded unsigned (taint '$t')"
      elif grep -q 'No such device' <<<"$out"; then
        ok "modprobe $mod: signature accepted, no hardware (ENODEV)"
      else
        bad "modprobe $mod: $out"
      fi
    done
  done
  g "journalctl -k -b | grep -iE 'LoadPin.*denied|module verification failed|Key was rejected'" | sed 's/^/    dmesg: /'
  echo "  kernel log, priority err and above:"
  g "journalctl -k -b -p err --no-pager -q" | sed 's/^/    /'
fi

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
