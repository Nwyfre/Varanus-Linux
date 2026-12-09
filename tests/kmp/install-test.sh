#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test our <name>-kmp-cachyos RPMs as Varanus would (Requires only): each KMP
# must pull in kernel-cachyos from :Kernel and its userspace package from Tumbleweed,
# its ksym() Requires must resolve, no -kmp-default or kernel-default may come along,
# and modinfo must find every module for the installed kernel-cachyos.
# Runs in a throwaway Tumbleweed container, with the RPMs from tools/local-build:
#   docker run --rm -v "$PWD/build-out/xpadneo:/rpms:ro" -v "$PWD/tests/kmp:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# NVIDIA: add NVIDIA's repo and install its userspace with the KMP, to check that
# nvidia-common-G07's "-kmp = <version>" resolves to ours:
#   -e EXTRA_REPO=https://download.nvidia.com/opensuse/tumbleweed/ \
#   -e EXTRA_PKGS="nvidia-video-G07 nvidia-open-driver-G07-signed-kmp-meta"
# Results: docs/research/kmp.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0
obs=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus
# kernel-cachyos comes from :Kernel; its Requires(pre): varanus-cpu-check from :Core.
zypper -n -q ar -f "${KERNEL_REPO:-$obs:/Kernel/x86_64_v3/}" varanus-kernel
zypper -n -q ar -f "${CORE_REPO:-$obs:/Core/x86_64_v3/}" varanus-core
[ -z "${EXTRA_REPO:-}" ] || zypper -n -q ar -f "$EXTRA_REPO" extra
zypper -n -q --gpg-auto-import-keys ref >/dev/null
read -ra extra_pkgs <<< "${EXTRA_PKGS:-}"

shopt -s nullglob
kmps=()
for f in /rpms/*-kmp-cachyos-*.rpm; do [[ $f == *debug* ]] || kmps+=("$f"); done
[ ${#kmps[@]} -gt 0 ] || { echo "no *-kmp-cachyos-*.rpm in /rpms"; exit 1; }

echo "== install ${kmps[*]##*/} ${extra_pkgs[*]} (--no-recommends, as solver.onlyRequires)"
zypper -n --no-gpg-checks in --no-recommends --auto-agree-with-licenses "${kmps[@]}" "${extra_pkgs[@]}" > /tmp/install.log 2>&1 \
  && ok "zypper install" || { bad "zypper install"; tail -30 /tmp/install.log; exit 1; }
grep -iE "warning|error|failed" /tmp/install.log | grep -v "^Retrieving" | sed 's/^/    log: /'
uname_r=$(rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p' | sort -V | tail -1)
[ -n "$uname_r" ] && ok "kernel-cachyos pulled in ($uname_r)" || bad "kernel-cachyos not installed"
other=$(rpm -qa --qf '%{NAME}\n' | grep -E -- '-kmp-(default|longterm)$|^kernel-(default|longterm)$' | tr '\n' ' ')
[ -z "$other" ] && ok "no Tumbleweed kernel or KMP pulled in" || bad "also installed: $other"
for p in "${extra_pkgs[@]}"; do
  rpm -q "$p" >/dev/null && ok "$(rpm -q "$p")" || bad "$p not installed"
done

for kmp in "${kmps[@]}"; do
  name=$(rpm -qp --qf '%{NAME}' "$kmp")
  base=${name%-kmp-cachyos}
  echo "== $name"
  rpm -q "$name" >/dev/null && ok "installed" || bad "not installed"
  # The userspace package (if Tumbleweed has one) must be installed at the KMP's version.
  if rpm -q "$base" >/dev/null 2>&1; then
    want=$(rpm -qp --qf '%{VERSION}' "$kmp"); want=${want%%_k*}
    have=$(rpm -q --qf '%{VERSION}' "$base")
    [ "$have" = "$want" ] && ok "userspace $base $have" || bad "userspace $base $have, KMP $want"
  fi
  n=$(rpm -qp --requires "$kmp" | grep -c "^ksym(cachyos:")
  [ "$n" -gt 0 ] && ok "$n ksym(cachyos:...) Requires (resolved, or zypper would have failed)" \
    || bad "no ksym(cachyos:...) Requires"
  while read -r f; do
    mod=$(basename "$f"); mod=${mod%%.ko*}
    vm=$(modinfo -k "$uname_r" -F vermagic "$mod" 2>/dev/null | cut -d' ' -f1)
    [ "$vm" = "$uname_r" ] && ok "modinfo $mod: vermagic $vm" || bad "modinfo $mod: '$vm'"
    signer=$(modinfo -k "$uname_r" -F signer "$mod" 2>/dev/null)
    echo "    signer: ${signer:-(unsigned; expected for local builds, OBS signs)}"
  done < <(rpm -qlp "$kmp" | grep -E '\.ko(\.[a-z]+)?$')
done

echo "== remove"
mapfile -t names < <(for k in "${kmps[@]}"; do rpm -qp --qf '%{NAME}\n' "$k"; done)
zypper -n rm "${names[@]}" >/dev/null 2>&1 && ok "removed ${names[*]}" || bad "remove"
echo "fails: $fails"
exit $((fails > 0))
