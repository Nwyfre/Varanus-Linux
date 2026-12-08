#!/bin/bash
# SPDX-License-Identifier: MIT
# varanus-cpu-check's %pretrans gate in a Tumbleweed VM, once per QEMU CPU model:
#   IvyBridge (x86-64-v2, no AVX2): zypper refuses the package with the gate's message;
#     VARANUS_SKIP_CPU_CHECK=1 installs it anyway
#   host (x86-64-v3 or newer here): zypper installs it
# Runs on the host (QEMU only). Inputs, under build-out/:
#   cpu-check/varanus-cpu-check-*.noarch.rpm   tools/local-build cpu-check
#   vm/tw-cloud.qcow2, vm/ovmf/                see tests/kernel-cachyos/vm-boot-test.sh
# Usage: tests/cpu-check/vm-test.sh
# Logs: build-out/vm/cpu-check-<model>/. Results: docs/research/cpu-check.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

pkg=$(ls build-out/cpu-check/varanus-cpu-check-*.noarch.rpm) || exit 1
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
SB=0 PORT=${PORT:-2243}
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh

for CPU in IvyBridge host; do
  W=build-out/vm/cpu-check-$CPU
  echo "== CPU model $CPU"
  vm_start || exit 1
  wait_ssh || exit 1
  g cloud-init status --wait >/dev/null 2>&1
  echo "  loader: $(g "/lib64/ld-linux-x86-64.so.2 --help | grep '^  x86-64-v' | sed 's/^ *//' | tr '\n' ';'")"
  v3=no; g "/lib64/ld-linux-x86-64.so.2 --help | grep -q 'x86-64-v3 (supported'" && v3=yes
  gput "$pkg" || exit 1
  rpm=/root/$(basename "$pkg")
  g "zypper -n --no-gpg-checks in $rpm" >"$W/install.log" 2>&1; rc=$?
  if [ "$v3" = no ]; then
    [ "$CPU" = IvyBridge ] && ok "loader reports no x86-64-v3" || bad "expected v3 on $CPU"
    { [ "$rc" -ne 0 ] && ! g "rpm -q varanus-cpu-check" >/dev/null; } \
      && ok "refused (zypper rc=$rc)" || bad "not refused (zypper rc=$rc)"
    grep -m1 "doesn't support x86-64-v3" "$W/install.log" | sed 's/^/    /'
    grep -q "doesn't support x86-64-v3" "$W/install.log" && ok "message shown" || bad "no message"
    g "VARANUS_SKIP_CPU_CHECK=1 zypper -n --no-gpg-checks in $rpm" >"$W/override.log" 2>&1
    g "rpm -q varanus-cpu-check" >/dev/null && ok "VARANUS_SKIP_CPU_CHECK=1 installs it" \
      || { bad "override didn't install"; tail -5 "$W/override.log"; }
  else
    [ "$CPU" = host ] && ok "loader reports x86-64-v3" || bad "unexpected v3 on $CPU"
    [ "$rc" -eq 0 ] && g "rpm -q varanus-cpu-check" >/dev/null && ok "installed (zypper rc=0)" \
      || { bad "not installed on a v3 CPU (rc=$rc)"; tail -5 "$W/install.log"; }
  fi
  stop_vm
done

echo "fails: $fails"
exit "$fails"
