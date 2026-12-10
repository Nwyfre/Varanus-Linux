#!/bin/bash
# SPDX-License-Identifier: MIT
# Test varanus-secureboot in a Tumbleweed VM with Secure Boot on (QEMU/KVM + OVMF with
# Microsoft keys): install it, then kernel-cachyos, check the boot check, the file
# trigger and the user notification, enroll the OBS cert with the helper, drive
# MokManager, and check the state after booting kernel-cachyos.
# Default: root is locked, so the kernel's own `mokutil --root-pw` enrollment fails and
# the helper must do it. ROOT_PW=1: root has a password, the kernel's scriptlet queues
# the cert, and nothing may ask the user to enroll it.
# Runs on the host (QEMU only). Inputs, under build-out/:
#   secureboot/varanus-secureboot-*.noarch.rpm   tools/local-build secureboot
#   obs-kernel/kernel-cachyos-*.x86_64.rpm        see tests/kernel-cachyos/signing-check.sh
#   vm/tw-cloud.qcow2, vm/ovmf/                   see tests/kernel-cachyos/vm-boot-test.sh
# Usage: [ROOT_PW=1] tests/secureboot/vm-test.sh
# Logs: build-out/vm/secureboot{,-rootpw}/. Results: docs/research/secureboot.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

SB=1   # read by tests/lib/vm.sh
export SB
PORT=${PORT:-2224}
MOKPW=varanus7   # one-time password; throwaway VM only
W=build-out/vm/secureboot; [ "${ROOT_PW:-0}" = 1 ] && W=build-out/vm/secureboot-rootpw
helper=$(ls build-out/secureboot/varanus-secureboot-*.noarch.rpm) || exit 1
kernel=$(ls build-out/obs-kernel/kernel-cachyos-[0-9]*.x86_64.rpm) || exit 1
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
vm_start || exit 1

FLAG=/run/varanus-secureboot/enroll-needed
U=gamer
# Run as $U in its systemd user instance (lingering, so it has a session bus).
ug() { g "systemd-run -q --user -M $U@ --wait --pipe $*"; }
# Wait up to $2 seconds for a guest command to succeed.
wait_for() { local i; for ((i = 0; i < $2; i++)); do g "$1" 2>/dev/null && return 0; sleep 1; done; return 1; }

echo "== boot 1: stock Tumbleweed, Secure Boot on, root $([ "${ROOT_PW:-0}" = 1 ] && echo 'has a password' || echo locked)"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
if [ "${ROOT_PW:-0}" = 1 ]; then
  g "echo root:$MOKPW | chpasswd"
else
  g "usermod -p '!*' root"
fi
echo "  root shadow field: $(g "getent shadow root | cut -d: -f2 | cut -c1-3")..."
# The stub notification server and a lingering desktop user to receive notifications.
g "zypper -n -q in --no-recommends python3-gobject typelib-1_0-Gio-2_0 >/dev/null" || bad "install stub deps"
g "useradd -m $U && loginctl enable-linger $U" || bad "create $U"
gput tests/secureboot/notify-stub.py "$helper" "$kernel" || exit 1
g "install -m 0755 /root/notify-stub.py /usr/local/bin/notify-stub"
wait_for "systemctl --user -M $U@ is-system-running --wait >/dev/null 2>&1 || systemctl --user -M $U@ is-active default.target" 30 >/dev/null
g "systemd-run -q --user -M $U@ --unit=notify-stub /usr/local/bin/notify-stub /home/$U/notify.log" \
  && ok "notification stub running" || bad "notification stub"

echo "== install $(basename "$helper")"
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$helper")" > "$W/install-helper.log" 2>&1 \
  && ok "zypper install" || { bad "zypper install"; tail -20 "$W/install-helper.log"; }
g "rpm -q mokutil libnotify-tools openssl" | sed 's/^/    /'
[ "$(g systemctl is-enabled varanus-secureboot-check.service)" = enabled ] \
  && ok "check service enabled (preset)" || bad "check service: $(g systemctl is-enabled varanus-secureboot-check.service)"
[ "$(g systemctl --global is-enabled varanus-secureboot-notify.path)" = enabled ] \
  && ok "notify path enabled globally (user preset)" || bad "notify path: $(g systemctl --global is-enabled varanus-secureboot-notify.path)"
g "test -L /etc/systemd/user/graphical-session.target.wants/varanus-secureboot-notify.path" \
  && ok "notify path wanted by graphical-session.target" || bad "no graphical-session.target.wants link"
# Stock Tumbleweed already has certs there, covered by shim's built-in openSUSE CA.
# shellcheck disable=SC2016  # expands in the guest
g 'for c in /etc/uefi/certs/*.crt; do echo "$c: $(rpm -qf "$c")"; done' | sed 's/^/    owner: /'
g "varanus-secureboot status" | sed 's/^/    /'
g "test ! -e $FLAG" && ok "no flag on stock Tumbleweed" || bad "flag set on stock Tumbleweed: $(g cat $FLAG)"
# graphical-session.target can't be started by hand (RefuseManualStart), so start the path.
g "systemctl --user -M $U@ start varanus-secureboot-notify.path" && ok "user path unit started" || bad "start path unit"
out=$(ug varanus-secureboot status 2>&1); rc=$?
[ "$rc" = 1 ] && grep -q "needs root" <<<"$out" && ok "non-root status refuses: $out" || bad "non-root status: rc $rc, $out"

echo "== install $(basename "$kernel")"
# With root locked the kernel's %post fails (exit 255), so zypper fails; the kernel stays.
g "zypper -n --no-gpg-checks in --no-recommends /root/$(basename "$kernel")" > "$W/install-kernel.log" 2>&1
echo "  zypper exit $?"
g "rpm -q kernel-cachyos" >/dev/null && ok "kernel-cachyos installed" \
  || { bad "kernel-cachyos not installed"; tail -30 "$W/install-kernel.log"; exit 1; }
grep -iE "warning|error|fail" "$W/install-kernel.log" | grep -v NOKEY | sed 's/^/    log: /'
g "ls /etc/uefi/certs" | sed 's/^/    cert: /'
sleep 3   # the file trigger starts the check with --no-block
g "journalctl -b -u varanus-secureboot-check.service -o cat -q --no-pager" | sed 's/^/    journal: /'
if [ "${ROOT_PW:-0}" = 1 ]; then
  g "mokutil --list-new 2>/dev/null | grep -q 'OBS Project'" && ok "kernel %post queued the cert (root has a password)" \
    || bad "kernel %post didn't queue the cert"
  g "test ! -e $FLAG" && ok "no flag: the cert is already queued" || bad "flag set though the cert is queued: $(g cat $FLAG)"
  sleep 5
  [ "$(g "cat /home/$U/notify.log 2>/dev/null | wc -l")" = 0 ] && ok "no notification" \
    || bad "notified: $(g cat /home/$U/notify.log)"
  out=$(g varanus-secureboot 2>&1)
  grep -q "already queued" <<<"$out" && ok "helper: already queued" || bad "helper: $out"
else
  g "mokutil --list-new 2>/dev/null | grep -q 'OBS Project'" && bad "cert queued though root is locked" \
    || ok "kernel %post didn't queue the cert (root locked)"
  wait_for "test -e $FLAG" 30 && ok "file trigger set the flag: $(g cat $FLAG)" || bad "no flag after kernel install"
  wait_for "test -s /home/$U/notify.log" 30 && ok "notification: $(g cat /home/$U/notify.log)" \
    || { bad "no notification"; g "journalctl --user -M $U@ -u varanus-secureboot-notify.service -o cat -q" | tail -5 | sed 's/^/    /'; }
  grep -q "urgency=2" <<<"$(g cat /home/$U/notify.log)" && ok "critical urgency" || bad "urgency not critical"
  g "varanus-secureboot status" | sed 's/^/    /'

  echo "== sudo varanus-secureboot (password via stdin)"
  g "printf '%s\n%s\n' $MOKPW $MOKPW | varanus-secureboot" > "$W/enroll.log" 2>&1 \
    && ok "helper exit 0" || bad "helper exit $?"
  sed 's/^/    /' "$W/enroll.log"
  g "mokutil --list-new 2>/dev/null | grep -q 'OBS Project'" && ok "cert queued (mokutil --list-new)" || bad "cert not queued"
  g "test ! -e $FLAG" && ok "flag cleared" || bad "flag still set"
  out=$(g varanus-secureboot 2>&1)
  grep -q "already queued" <<<"$out" && ok "second run: already queued" || bad "second run: $out"
fi

echo "== boot 2: MokManager enrollment, then kernel-cachyos"
reboot_vm mok || exit 1
uname_r=$(g "rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p'")
[ "$(g uname -r)" = "$uname_r" ] && ok "booted $uname_r" || bad "booted $(g uname -r), not $uname_r"
g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled in MOK" || bad "OBS cert not enrolled"
grep -qx success <<<"$(g "systemctl show -p Result --value varanus-secureboot-check.service")" \
  && ok "check service ran at boot" || bad "check service: $(g systemctl status varanus-secureboot-check.service | head -5)"
g "test ! -e $FLAG" && ok "no flag after enrollment" || bad "flag set after enrollment"
g varanus-secureboot status > "$W/status.log"
sed 's/^/    /' "$W/status.log"
grep -q "^  enrolled" "$W/status.log" && ok "status: enrolled (cert is also in the running kernel's keyring)" || bad "status wrong"
# Why the helper passes --ignore-keyring: without it mokutil reports the built-in key instead.
obs=$(g "grep -l 'OBS Project' /etc/uefi/certs/*.crt")   # DER keeps the CN as plain text
echo "  without --ignore-keyring: $(g "mokutil --test-key $obs 2>&1; echo rc=\$?" | tr '\n' ' ')"
# What a user's mokutil sees: mok-variables is root-only, so it reads the efivars mirror.
echo "  as $U: $(ug "mokutil --ignore-keyring --ca-check --test-key $obs" 2>&1 | tr '\n' ' ')"
g "ls -l /sys/firmware/efi/mok-variables/ /sys/firmware/efi/efivars/MokListRT-* 2>&1" | sed 's/^/    perms: /'
out=$(g varanus-secureboot)
grep -q "is enrolled" <<<"$out" && ok "helper: nothing to do" || bad "helper: $out"

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
