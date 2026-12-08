#!/bin/bash
# SPDX-License-Identifier: MIT
# Install test against the published OBS repos: does varanus-gaming resolve on an
# x86-64-v3 CPU, and does a CPU below v3 get the readable "nothing provides
# 'varanus-needs-x86-64-v3-cpu'" error? Dry runs only.
# Run (on an x86-64-v3 host): docker run --rm -v "$PWD/tests/cpu-check:/t:ro" opensuse/tumbleweed bash /t/repo-install.sh
# "Old CPU" is simulated with "arch = x86_64" in /etc/zypp/zypp.conf.d (docs/research/cpu-check.md).
base=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:
for sub in Core Gaming; do
  zypper -q ar -f "$base/$sub/x86_64_v3/" "varanus-${sub,,}" || { echo "setup failed"; exit 1; }
done
zypper -q --gpg-auto-import-keys ref >/dev/null 2>&1 || { echo "refresh failed"; exit 1; }

echo "== x86_64_v3 RPMs in the repos (name | version | arch):"
zypper -q se -s -r varanus-core -r varanus-gaming 2>/dev/null | grep x86_64_v3 | cut -d'|' -f2,4,5 | tr -s ' ' | sed 's/^/  /'

run() { # label
  echo "== $1"
  out=$(zypper -n in -D varanus-gaming 2>&1); rc=$?
  echo "$out" | grep -E "^Problem|nothing provides|not installable" | sed 's/^/   /'
  [ "$rc" = 0 ] && echo "$out" | grep -A3 'NEW packages' | grep -oE '(varanus-needs-x86-64-v3-cpu|ananicy-cpp)' | sort -u | sed 's/^/   pulls: /'
  echo "   exit $rc"
}
run "this CPU"
mkdir -p /etc/zypp/zypp.conf.d
printf '[main]\narch = x86_64\n' > /etc/zypp/zypp.conf.d/90-old-cpu.conf
run "arch = x86_64 (CPU below v3)"
