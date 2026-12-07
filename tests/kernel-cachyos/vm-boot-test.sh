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
# Usage: [SECUREBOOT=1] [EXTRA_CMDLINE=...] tests/kernel-cachyos/vm-boot-test.sh
# Logs and screenshots: build-out/vm/run{,-sb}/. Results: docs/research/kernel-cachyos.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

RPMS=${RPMS:-build-out/obs-kernel}
BASE=${BASE:-build-out/vm/tw-cloud.qcow2}
OVMF=${OVMF:-build-out/vm/ovmf}
PORT=${PORT:-2222}
SB=${SECUREBOOT:-0}
ROOTPW=varanus   # MOK password = root's (--root-pw); throwaway VM only
rpm=$(ls "$RPMS"/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
if [ "$SB" = 1 ]; then
  W=build-out/vm/run-sb code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$OVMF/ovmf-x86_64-ms-4m-vars.bin
else
  W=build-out/vm/run code=$OVMF/ovmf-x86_64-4m-code.bin vars=$OVMF/ovmf-x86_64-4m-vars.bin
fi

rm -rf "$W" && mkdir -p "$W/seed"
ssh-keygen -q -t ed25519 -N '' -f "$W/key"
cat > "$W/seed/user-data" <<EOF
#cloud-config
disable_root: false
users:
  - name: root
    ssh_authorized_keys: ["$(cat "$W/key.pub")"]
EOF
printf 'instance-id: varanus-boot-test\nlocal-hostname: varanus-test\n' > "$W/seed/meta-data"
xorriso -as mkisofs -quiet -V cidata -J -R -o "$W/seed.iso" "$W/seed" 2>/dev/null
qemu-img create -q -f qcow2 -b "$(realpath "$BASE")" -F qcow2 "$W/disk.qcow2" 12G
cp "$vars" "$W/vars.bin"

qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 4G \
  -drive if=pflash,format=raw,readonly=on,file="$code" \
  -drive if=pflash,format=raw,file="$W/vars.bin" \
  -drive file="$W/disk.qcow2",if=virtio -cdrom "$W/seed.iso" \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
  -display none -vga std -serial file:"$W/serial.log" \
  -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
# shellcheck disable=SC2329  # called from the EXIT trap
stop_vm() { [ -f "$W/qemu.pid" ] && kill "$(cat "$W/qemu.pid")" 2>/dev/null; rm -f "$W/qemu.pid"; }
trap stop_vm EXIT
mon() { echo "$*" | socat - unix-connect:"$W/mon.sock" >/dev/null; }
shot() { mon screendump "$(realpath "$W")/$1.ppm"; sleep 0.5; }   # view: magick x.ppm x.png
keys() { local k; for k in "$@"; do mon sendkey "$k"; sleep 0.4; done; }
g() { ssh -q -i "$W/key" -p "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -o ConnectTimeout=5 -o BatchMode=yes root@127.0.0.1 "$@"; }
wait_ssh() {
  for _ in $(seq 60); do g true 2>/dev/null && return 0; sleep 3; done
  shot ssh-timeout; echo "  no ssh; screen in $W/ssh-timeout.ppm, serial tail:"
  tail -c 600 "$W/serial.log" | tr -d '\r'; echo; return 1
}
firmware_starts() { grep -ac 'BdsDxe: starting' "$W/serial.log"; }
reboot_vm() {   # guest reboot; QEMU stays up, so serial.log continues
  local n; n=$(firmware_starts)
  g systemctl reboot
  timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
  if [ "${1:-}" = mok ]; then
    # shim's MokManager: "Press any key" (10 s) > Enroll MOK > Continue > Yes > password > Reboot
    sleep 2; shot mok-prompt
    keys spc; keys down ret; keys down ret; keys down ret
    local i; for ((i = 0; i < ${#ROOTPW}; i++)); do keys "${ROOTPW:i:1}"; done
    keys ret; shot mok-done; keys ret
  fi
  wait_ssh
}

echo "== boot 1: stock Tumbleweed ($(basename "$BASE")), secure boot: $SB"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
echo "  kernel $(g uname -r) ($(g "rpm -qf /boot/vmlinuz-\$(uname -r)"))"
if [ "$SB" = 1 ]; then
  g "zypper -n -q in --no-recommends mokutil >/dev/null; echo root:$ROOTPW | chpasswd 2>/dev/null"
  g mokutil --sb-state | grep -q 'SecureBoot enabled' && ok "SecureBoot enabled" || bad "SB state: $(g mokutil --sb-state 2>&1)"
fi
if [ -n "${EXTRA_CMDLINE:-}" ]; then   # the kernel's %post regenerates grub.cfg
  g "sed -i 's|^GRUB_CMDLINE_LINUX_DEFAULT=\"|&$EXTRA_CMDLINE |' /etc/default/grub"
  echo "  extra kernel cmdline: $EXTRA_CMDLINE"
fi

echo "== install $(basename "$rpm") (--no-recommends, as solver.onlyRequires)"
scp -q -i "$W/key" -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  "$rpm" root@127.0.0.1:/root/ || exit 1
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$rpm")" > "$W/install.log" 2>&1 \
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
  g getenforce | grep -qx Enforcing && ok "SELinux enforcing" || bad "SELinux: $(g getenforce 2>&1)"
  g "findmnt -no FSTYPE /boot/efi" | grep -qx vfat && ok "/boot/efi mounted" || bad "/boot/efi not mounted"
  g "modprobe ntsync && lsmod | grep -q ntsync" && ok "modprobe ntsync (module from the root fs)" || bad "modprobe ntsync"
  if [ "$SB" = 1 ]; then
    g mokutil --sb-state | grep -q 'SecureBoot enabled' && ok "still SecureBoot enabled" || bad "SB off after enrollment"
    g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled in MOK" || bad "OBS cert not enrolled"
  fi
  g "journalctl -k -b | grep -iE 'LoadPin.*denied|module verification failed'" | sed 's/^/    dmesg: /'
  echo "  kernel log, priority err and above:"
  g "journalctl -k -b -p err --no-pager -q" | sed 's/^/    /'
fi

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
