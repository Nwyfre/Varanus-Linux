#!/bin/bash
# SPDX-License-Identifier: MIT
# Installer experiment: install Varanus with stock Agama (the Tumbleweed installer image from
# systemsmanagement:Agama:Release) in a QEMU/KVM + OVMF VM, Secure Boot on by default, then
# boot the result and check it against what decisions.md asks of the installer.
#   - Boot the unmodified ISO. A second disk labelled OEMDRV holds autoinst.json, which Agama
#     loads by itself; its only content is a pre script that lets our ssh key in.
#   - Over ssh: add tests/installer/varanus-product.yaml as an Agama product, load the
#     "image" config (product, onlyRequired, our OBS repos, the post script
#     tests/installer/varanus-post.sh), then the first user as a separate load, the way the
#     web UI sets it after the image defaults. Then `agama install`.
#   - Power off, boot the disk (same UEFI vars), answer MokManager with the user's password,
#     and check the installed system over ssh.
# Inputs: build-out/vm/agama/agama.iso (agama-installer.x86_64-openSUSE.iso, see the research
# note), build-out/vm/ovmf/ (as tests/lib/vm.sh). Needs network (packages come from
# download.opensuse.org; our OBS repos can be as slow as 40 KB/s). Takes 20 min to 2 h.
# Usage: [SECUREBOOT=0] [RESUME=1] tests/installer/agama-vm-test.sh
#   RESUME=1: pick up a run whose VM is still installing (e.g. after the caller died).
#   MIRROR=1: take our OBS repos from build-out/vm/varanus-mirror (tests/installer/mirror-repos.py),
#   served on the host; same signed metadata, so the GPG check is unchanged.
#   LOCAL_RPMS="build-out/base ..." (with MIRROR=1): also serve those dirs' binary RPMs as an
#   unsigned repo at priority 90, to test package changes not yet on OBS.
# Logs: build-out/vm/agama-run/. Results: docs/research/installer.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
# The braces make bash read the whole file before running it, so editing it mid-run is safe.
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

ISO=${ISO:-build-out/vm/agama/agama.iso}
PORT=${PORT:-2223}
SB=${SECUREBOOT:-1}
RESUME=${RESUME:-0}
MIRROR=${MIRROR:-0}
LOCAL_RPMS=${LOCAL_RPMS:-}
W=build-out/vm/agama-run; [ "$SB" = 1 ] || W=build-out/vm/agama-run-nosb
USERNAME=gamer
USERPW=varanus-test   # first user's password, also the MOK password; throwaway VM only
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
MOKPW=$USERPW
FPR=0D985E0046888A1368D57B7092F2ED99017F0948   # home:johnny_swingdice OBS signing key
REPO_URL='https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/{p}/x86_64_v3/'
MIRROR_PORT=${MIRROR_PORT:-8089}
[ -n "$LOCAL_RPMS" ] && [ "$MIRROR" != 1 ] && { echo "LOCAL_RPMS needs MIRROR=1"; exit 1; }
[ "$MIRROR" = 1 ] && REPO_URL="http://10.0.2.2:$MIRROR_PORT/{p}/"   # QEMU user net: host loopback
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
[ -f "$ISO" ] || { echo "missing $ISO"; exit 1; }

if [ "$SB" = 1 ]; then
  code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$OVMF/ovmf-x86_64-ms-4m-vars.bin
else
  code=$OVMF/ovmf-x86_64-4m-code.bin vars=$OVMF/ovmf-x86_64-4m-vars.bin
fi
qemu_up() {   # $@: extra drives
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" \
    -drive file="$W/disk.qcow2",if=virtio "$@" \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid"
}
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() { stop_vm; [ -n "${srv:-}" ] && kill "$srv" 2>/dev/null; }
if [ "$MIRROR" = 1 ]; then
  [ -f build-out/vm/varanus-mirror/Kernel/repodata/repomd.xml ] || { echo "no mirror; run tests/installer/mirror-repos.py"; exit 1; }
  rm -rf build-out/vm/varanus-mirror/local
  if [ -n "$LOCAL_RPMS" ]; then
    mkdir -p build-out/vm/varanus-mirror/local
    for d in $LOCAL_RPMS; do find "$d" -maxdepth 1 -name '*.rpm' ! -name '*.src.rpm' -exec cp {} build-out/vm/varanus-mirror/local/ \;; done
    tools/tw createrepo_c -q build-out/vm/varanus-mirror/local || exit 1
    echo "== local repo: $(find build-out/vm/varanus-mirror/local -name '*.rpm' -printf '%f ')"
  fi
  python3 -m http.server --bind 127.0.0.1 --directory build-out/vm/varanus-mirror "$MIRROR_PORT" \
    > "$W.mirror.log" 2>&1 & srv=$!
  trap cleanup EXIT
fi
wait_long_ssh() { wait_ssh 2>/dev/null || wait_ssh; }

if [ "$RESUME" = 1 ]; then
  # Attach to a VM this script started earlier whose run was cut off; the install goes on.
  [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || { echo "no VM running in $W"; exit 1; }
  trap cleanup EXIT
  echo "== resume: the install already running in $W"
else
  rm -rf "$W" && mkdir -p "$W/oemdrv"
  ssh-keygen -q -t ed25519 -N '' -f "$W/key"
  cp "$vars" "$W/vars.bin"
  qemu-img create -q -f qcow2 "$W/disk.qcow2" 40G

  # OEMDRV profile: only a pre script, so nothing is configured or installed by it.
  python3 - "$W/key.pub" > "$W/oemdrv/autoinst.json" <<'EOF'
import json, sys
key = open(sys.argv[1]).read().strip()
pre = ("#!/bin/bash\ninstall -d -m700 /root/.ssh\n"
       f"echo '{key}' > /root/.ssh/authorized_keys\nchmod 600 /root/.ssh/authorized_keys\n"
       "systemctl start sshd.service\n")
print(json.dumps({"scripts": {"pre": [{"name": "test-ssh", "content": pre}]}}))
EOF
  xorriso -as mkisofs -quiet -V OEMDRV -J -R -o "$W/oemdrv.iso" "$W/oemdrv" 2>/dev/null

  # The "image" config: what a Varanus installer image would load before the user arrives.
  python3 - tests/installer/varanus-post.sh "$REPO_URL" "$FPR" "${LOCAL_RPMS:+http://10.0.2.2:$MIRROR_PORT/local/}" > "$W/profile.json" <<'EOF'
import json, sys
post, url, fpr, local = open(sys.argv[1]).read(), sys.argv[2], sys.argv[3], sys.argv[4]
repos = [{"alias": f"varanus-{p.lower()}", "url": url.format(p=p), "gpgFingerprints": [fpr]}
         for p in ("Core", "Gaming", "Kernel")]
if local:
    repos.append({"alias": "varanus-local", "url": local, "allowUnsigned": True, "priority": 90})
print(json.dumps({
    "product": {"id": "Varanus"},
    "software": {"onlyRequired": True, "extraRepositories": repos},
    "scripts": {"post": [{"name": "varanus-post", "chroot": False, "content": post}]},
    # Agama ignores mount_options in a product's volume_templates (2026-12-10), so the
    # profile sets them: "/" named with its options, the product's other volumes generated.
    "storage": {"drives": [{"partitions": [
        {"search": "*", "delete": True},
        {"filesystem": {"path": "/", "mountOptions": ["compress=zstd:1"]}},
        {"generate": "default"}]}]},
}, indent=2))
EOF
  printf '{"user": {"fullName": "Test Gamer", "userName": "%s", "password": "%s", "hashedPassword": false}}\n' \
    "$USERNAME" "$USERPW" > "$W/user.json"


  echo "== boot the Agama ISO ($(basename "$(realpath "$ISO")")), secure boot: $SB"
  qemu_up -drive file="$W/oemdrv.iso",if=virtio,format=raw,readonly=on \
    -drive file="$ISO",media=cdrom,readonly=on || exit 1
  trap cleanup EXIT
  wait_long_ssh || { bad "no ssh into the installer (OEMDRV pre script)"; exit 1; }
  ok "OEMDRV autoinst.json picked up (pre script ran)"
  echo "  agama: $(g "rpm -q agama agama-products-opensuse | tr '\n' ' '")"
  echo "  kernel cmdline: $(g cat /proc/cmdline)"

  echo "== configure: Varanus product, image config, then the user"
  g "systemctl mask --runtime --now agama-autoinstall.service" >/dev/null 2>&1
  gput tests/installer/varanus-product.yaml "$W/profile.json" "$W/user.json" || exit 1
  g "cp /root/varanus-product.yaml /usr/share/agama/products.d/varanus.yaml && systemctl restart agama.service agama-web-server.service" \
    || bad "restart Agama with the product file"
  for _ in $(seq 60); do g "agama config show" >/dev/null 2>&1 && break; sleep 3; done
  g "agama config load < /root/profile.json" > "$W/load-profile.log" 2>&1 \
    && ok "image config loaded (product Varanus, onlyRequired, 3 OBS repos, post script)" \
    || { bad "image config load: $(tail -5 "$W/load-profile.log")"; }
  g "agama config load < /root/user.json" > "$W/load-user.log" 2>&1 && ok "first user loaded" \
    || bad "user load: $(tail -5 "$W/load-user.log")"
  # Recorded without the password value.
  g "agama config show" | python3 -c '
import json, sys
c = json.load(sys.stdin)
u = c.get("user", {})
print("  config: product", c.get("product", {}).get("id"),
      "| onlyRequired", c.get("software", {}).get("onlyRequired"),
      "| repos", len(c.get("software", {}).get("extraRepositories", [])),
      "| post scripts", len(c.get("scripts", {}).get("post", [])),
      "| user", u.get("userName"), "| password shown in plain text:",
      bool(u.get("password")) and not u.get("hashedPassword"))'

  if [ -n "$LOCAL_RPMS" ]; then
    # allowUnsigned covers repo metadata only: zypp still asks about each unsigned package,
    # and predefined answers load only before the install starts.
    find build-out/vm/varanus-mirror/local -name '*.rpm' -printf '%f\n' | python3 -c '
import json, sys
names = [f.rsplit("-", 2)[0] for f in sys.stdin.read().split()]
print(json.dumps({"answers": [{"class": "packageProvideError", "data": {"package": n}, "answer": "Ignore"}
                              for n in names]}))' > "$W/answers.json"
    gput "$W/answers.json" && g "agama questions answers /root/answers.json" \
      && ok "answers for unsigned local packages loaded" || bad "load answers.json"
  fi
  echo "== agama install (log: $W/install.log)"
  g "nohup bash -c 'agama install; echo rc=\$?' > /var/log/varanus-install.log 2>&1 &" </dev/null
fi
start=$(date +%s)
while g "pgrep -f '^agama install'" >/dev/null 2>&1; do
  (( $(date +%s) - start > 7200 )) && { bad "install still running after 2 h"; break; }
  sleep 20
done
g "cat /var/log/varanus-install.log" > "$W/install.log" 2>&1
echo "  install took $(( ($(date +%s) - start) / 60 )) min; $(tail -1 "$W/install.log")"
grep -q '^rc=0' "$W/install.log" && ok "agama install" || { bad "agama install"; tail -20 "$W/install.log"; }
g "cat /var/log/varanus-post.log" > "$W/post.log" 2>&1
grep -q '^== varanus-post' "$W/post.log" && ok "post script ran" || bad "post script did not run"
sed -n 's/^RESULT /  post: /p; s/^-- /  post: /p' "$W/post.log"
g "journalctl -b --no-pager" > "$W/installer-journal.log" 2>&1
g "tar czf - /var/log/agama* 2>/dev/null" > "$W/agama-logs.tgz" 2>/dev/null

echo "== power off, boot the installed disk"
g "systemctl poweroff" >/dev/null 2>&1
for _ in $(seq 60); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || break; sleep 2; done
stop_vm; mv "$W/serial.log" "$W/serial-install.log"
qemu_up || exit 1
if [ "$SB" = 1 ]; then
  # First boot: shim finds the queued key and starts MokManager (see tests/lib/vm.sh reboot_vm).
  timeout 120 bash -c "until grep -aq 'BdsDxe: starting' '$W/serial.log'; do sleep 0.2; done"
  sleep 2; shot mok-prompt
  keys spc; keys down ret; keys down ret; keys down ret
  typetext "$MOKPW"
  keys ret; shot mok-done; keys ret
fi
wait_long_ssh || { bad "no ssh into the installed system"; exit 1; }
ok "installed system boots, ssh up"

echo "== installed system"
running=$(g uname -r)
echo "  kernel: $running; cmdline: $(g cat /proc/cmdline)"
[[ $running == *cachyos* ]] && ok "booted kernel-cachyos by default" || bad "default boot is $running"
state=$(g systemctl is-system-running)
[ "$state" = running ] && ok "system running" || { bad "system state: $state"; g "systemctl --failed --no-legend" | sed 's/^/    /'; }
if [ "$SB" = 1 ]; then
  grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "SecureBoot enabled" || bad "SB: $(g mokutil --sb-state 2>&1)"
  g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled with the user's password" || bad "OBS cert not enrolled"
fi
grep -qx Enforcing <<<"$(g getenforce)" && ok "SELinux enforcing" || bad "SELinux: $(g getenforce 2>&1)"
# patterns-glibc-hwcaps-x86_64_v3 is let through: zypp adds it on any x86-64-v3 CPU through its
# Supplements (glibc + CPU modalias), even with onlyRequired.
pats=$(g "rpm -qa 'patterns-*' | grep -v '^patterns-glibc-hwcaps-'")
[ -z "$pats" ] && ok "no patterns installed (hwcaps trigger aside: $(g "rpm -qa 'patterns-glibc-hwcaps-*'"))" \
  || bad "patterns installed: $(tr '\n' ' ' <<<"$pats")"
echo "  packages installed: $(g 'rpm -qa | wc -l')"
inr=$(g "zypper -n --no-refresh inr --dry-run 2>/dev/null | grep -cE '^ *[a-z0-9]' ")
echo "  zypper inr --dry-run would add Recommends: $(g "zypper -n --no-refresh inr --dry-run 2>/dev/null | grep -E 'NEW package|new packages? to install'" | tr '\n' ' ') ($inr lines)"
g "test -f /usr/etc/zypp/zypp.conf.d/50-varanus.conf" && ok "varanus-settings onlyRequires drop-in present" || bad "no 50-varanus.conf"
g "zypper -n --no-refresh lr -u" | grep -ci varanus | xargs -I{} echo "  varanus repos in the target: {}"
opts=$(g "findmnt -no OPTIONS /")
[[ $opts == *compress=zstd:1* ]] && ok "/ mounted with compress=zstd:1" || bad "/ options: $opts"
g "grep -E ' / ' /etc/fstab" | sed 's/^/    fstab: /'
echo "  btrfs default subvolume: $(g 'btrfs subvolume get-default /')"
g "snapper --no-dbus list-configs 2>/dev/null | grep -q root" && ok "snapper root config" || bad "no snapper root config"
echo "  bootloader: $(g "grep -h LOADER_TYPE /etc/sysconfig/bootloader")"
ids=$(g "id $USERNAME")
echo "  $ids"
for grp in wheel gamemode lact; do
  [[ $ids == *"($grp)"* ]] && ok "$USERNAME in $grp" || bad "$USERNAME not in $grp"
done
g "rpm -q kernel-cachyos kernel-default varanus-base varanus-settings varanus-secureboot lact shadow" | sed 's/^/    /'
# What Tumbleweed gets from Recommends and patterns, and varanus-base now Requires.
for p in snapper-zypp-plugin grub2-snapper-plugin btrfsmaintenance purge-kernels-service iproute2 hostname; do
  g "rpm -q $p" >/dev/null && ok "$p installed" || bad "$p missing"
done
# Tumbleweed's repos: Agama doesn't carry its installation repos over; openSUSE-repos-* does.
grep -q ' openSUSE .* ris' <<<"$(g "zypper -n ls")" && ok "Tumbleweed repo service present ($(g "rpm -q --whatprovides openSUSE-repos"))" \
  || bad "no Tumbleweed repo service: $(g "zypper -n ls" | tail -3)"
# snapper-zypp-plugin at work: a zypper install makes a pre/post snapshot pair.
before=$(g "snapper --no-dbus list --columns number | tail -1")
g "zypper -n in --no-recommends tree" >/dev/null 2>&1
after=$(g "snapper --no-dbus list --type pre-post --columns pre-number,post-number,description | tail -1")
[[ $after == *zypp* ]] && ok "zypper install made a pre/post snapshot pair (last before: $before; now: $(xargs <<<"$after"))" \
  || bad "no zypp snapshot after zypper install: $after"

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
}
