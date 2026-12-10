#!/bin/bash
# SPDX-License-Identifier: MIT
# Shared helpers for VM tests: a Tumbleweed cloud image under QEMU/KVM + OVMF, reached
# over ssh as root, with shim's MokManager driven over the QEMU monitor. Source it from
# the repo root after setting:
#   W     work dir (wiped)          PORT  host port forwarded to the guest's ssh
#   SB    1 = Secure Boot (Microsoft keys)            MOKPW  password typed in MokManager
# Optional: BASE (cloud image), OVMF (dir with ovmf-x86_64-{,ms-}4m-{code,vars}.bin),
#   SEED (cloud-init, or combustion for the btrfs kvm-and-xen image), SIZE (overlay disk),
#   CPU (QEMU -cpu model; host by default), MEM (guest RAM, 4G by default),
#   EXTRA (more QEMU arguments, split on spaces, e.g. extra disks).
# Users: tests/kernel-cachyos/vm-boot-test.sh, tests/secureboot/vm-test.sh, tests/boot-default/.

BASE=${BASE:-build-out/vm/tw-cloud.qcow2}
OVMF=${OVMF:-build-out/vm/ovmf}
SEED=${SEED:-cloud-init}
SIZE=${SIZE:-12G}
CPU=${CPU:-host}
MEM=${MEM:-4G}
EXTRA=${EXTRA:-}

# Boots a fresh overlay of $BASE with cloud-init (or combustion) giving root our ssh key.
vm_start() {
  local code vars
  if [ "$SB" = 1 ]; then
    code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$OVMF/ovmf-x86_64-ms-4m-vars.bin
  else
    code=$OVMF/ovmf-x86_64-4m-code.bin vars=$OVMF/ovmf-x86_64-4m-vars.bin
  fi
  rm -rf "$W" && mkdir -p "$W/seed"
  ssh-keygen -q -t ed25519 -N '' -f "$W/key"
  if [ "$SEED" = combustion ]; then
    # The kvm-and-xen image has no cloud-init: combustion runs this script on first
    # boot. The last two lines keep the jeos-firstboot wizard from waiting on the console.
    mkdir -p "$W/seed/combustion"
    cat > "$W/seed/combustion/script" <<EOF
#!/bin/bash
mkdir -pm700 /root/.ssh
echo '$(cat "$W/key.pub")' > /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
systemctl enable sshd.service
rm -f /var/lib/YaST2/reconfig_system
systemctl disable jeos-firstboot.service 2>/dev/null || true
EOF
    xorriso -as mkisofs -quiet -V combustion -J -R -o "$W/seed.iso" "$W/seed" 2>/dev/null
  else
    cat > "$W/seed/user-data" <<EOF
#cloud-config
disable_root: false
users:
  - name: root
    ssh_authorized_keys: ["$(cat "$W/key.pub")"]
EOF
    printf 'instance-id: varanus-vm-test\nlocal-hostname: varanus-test\n' > "$W/seed/meta-data"
    xorriso -as mkisofs -quiet -V cidata -J -R -o "$W/seed.iso" "$W/seed" 2>/dev/null
  fi
  qemu-img create -q -f qcow2 -b "$(realpath "$BASE")" -F qcow2 "$W/disk.qcow2" "$SIZE"
  cp "$vars" "$W/vars.bin"
  # shellcheck disable=SC2086  # EXTRA is a word list
  qemu-system-x86_64 -machine q35,accel=kvm -cpu "$CPU" -smp 4 -m "$MEM" $EXTRA \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" \
    -drive file="$W/disk.qcow2",if=virtio -cdrom "$W/seed.iso" \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || return 1
  trap stop_vm EXIT
}
stop_vm() { [ -f "$W/qemu.pid" ] && kill "$(cat "$W/qemu.pid")" 2>/dev/null; rm -f "$W/qemu.pid"; }
mon() { echo "$*" | socat - unix-connect:"$W/mon.sock" >/dev/null; }
shot() { mon screendump "$(realpath "$W")/$1.ppm"; sleep 0.5; }   # view: magick x.ppm x.png
keys() { local k; for k in "$@"; do mon sendkey "$k"; sleep 0.4; done; }
# Types a string with sendkey: letters and digits as themselves, shift- for capitals; the
# punctuation below by key name (US layout, as MokManager reads it). Others are refused.
typetext() {
  local s=$1 c i
  for ((i = 0; i < ${#s}; i++)); do
    c=${s:i:1}
    case $c in
      [a-z0-9]) keys "$c" ;;
      [A-Z]) keys "shift-${c,}" ;;
      -) keys minus ;; _) keys shift-minus ;; .) keys dot ;; ,) keys comma ;;
      ' ') keys spc ;; /) keys slash ;; '=') keys equal ;; '!') keys shift-1 ;;
      *) echo "typetext: no key for '$c'" >&2; return 1 ;;
    esac
  done
}
ssh_opts() { echo -q -i "$W/key" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null; }
# shellcheck disable=SC2046  # ssh_opts is a word list
g() { ssh $(ssh_opts) -p "$PORT" -o ConnectTimeout=5 -o BatchMode=yes root@127.0.0.1 "$@"; }
# shellcheck disable=SC2046
gput() { scp $(ssh_opts) -P "$PORT" "$@" root@127.0.0.1:/root/; }   # copy files to /root
wait_ssh() {
  for _ in $(seq 60); do g true 2>/dev/null && return 0; sleep 3; done
  shot ssh-timeout; echo "  no ssh; screen in $W/ssh-timeout.ppm, serial tail:"
  tail -c 600 "$W/serial.log" | tr -d '\r'; echo; return 1
}
firmware_starts() { grep -ac 'BdsDxe: starting' "$W/serial.log"; }
# Guest reboot (QEMU stays up, so serial.log continues). With "mok", answer shim's
# MokManager: "Press any key" (10 s) > Enroll MOK > Continue > Yes > $MOKPW > Reboot.
reboot_vm() {
  local n; n=$(firmware_starts)
  g systemctl reboot
  timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
  if [ "${1:-}" = mok ]; then
    sleep 2; shot mok-prompt
    keys spc; keys down ret; keys down ret; keys down ret
    typetext "$MOKPW"
    keys ret; shot mok-done; keys ret
  fi
  wait_ssh
}
