#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-nvidia with NVIDIA's Tumbleweed repo, as Varanus would (Requires
# only), in a throwaway Tumbleweed container. With kernel-cachyos (installed with the meta,
# or before it) our -kmp-cachyos must satisfy the -kmp-meta, at the userspace's version,
# with no -kmp-default or kernel-default. Run from the repo root after tools/local-build
# nvidia and cpu-check, with kernel-cachyos and its KMP from OBS
# (tools/tw osc getbinaries) in build-out/obs-kernel-7.3.8 and build-out/obs-kmp:
#   for o in together kernel-first both-kernels no-kernel; do
#     docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-nvidia:/t:ro" \
#       opensuse/tumbleweed bash /t/install-test.sh "$o"; done
# both-kernels: as together, plus kernel-default (Varanus's fallback kernel): the meta
# must still bring no -kmp-default. no-kernel (informational): the meta alone, as on
# stock Tumbleweed.
# Results: docs/research/kmp.md
set -uo pipefail
order=${1:?usage: install-test.sh together|kernel-first|both-kernels|no-kernel}
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: [$order] $d"; else echo "FAIL: [$order] $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
inst() {
  zypper -n --no-gpg-checks in --no-recommends --auto-agree-with-licenses "$@" >/tmp/install.log 2>&1 \
    || { echo "FAIL: [$order] install $*"; tail -30 /tmp/install.log; exit 1; }
}

zypper -n -q ar -f https://download.nvidia.com/opensuse/tumbleweed/ nvidia
zypper -n -q ar -f -t plaindir dir:/rpms/obs-kernel-7.3.8 kernel
zypper -n -q ar -f -t plaindir dir:/rpms/obs-kmp kmp
zypper -n -q --gpg-auto-import-keys ref >/dev/null
meta=(/rpms/nvidia/varanus-nvidia-[0-9]*.noarch.rpm)
# kernel-cachyos Requires(pre) varanus-cpu-check (from :Core).
kernel=(kernel-cachyos /rpms/cpu-check/varanus-cpu-check-[0-9]*.noarch.rpm)

case "$order" in
  together)     inst "${meta[@]}" "${kernel[@]}" ;;
  kernel-first) inst "${kernel[@]}"; inst "${meta[@]}" ;;
  both-kernels) inst "${meta[@]}" "${kernel[@]}" kernel-default ;;
  no-kernel)    inst "${meta[@]}" ;;
  *)            echo "unknown order $order" >&2; exit 2 ;;
esac
echo "PASS: [$order] installed $(rpm -q varanus-nvidia nvidia-video-G07 | tr '\n' ' ')"
for p in nvidia-video-G07 nvidia-gl-G07 nvidia-common-G07 nvidia-compute-G07 \
         nvidia-compute-utils-G07 nvidia-open-driver-G07-signed-kmp-meta switcheroo-control; do
  check "installed: $p" quiet rpm -q "$p"
done
echo "INFO: [$order] KMPs: $(rpm -qa --qf '%{NAME}-%{VERSION}\n' '*-kmp-*' | grep -v kmp-meta | tr '\n' ' ')"

if [ "$order" = no-kernel ]; then
  check "kernel-cachyos not installed" quiet bash -c '! rpm -q kernel-cachyos'
  echo "INFO: [$order] kernels: $(rpm -qa --qf '%{NAME}-%{VERSION}\n' 'kernel-*' | tr '\n' ' ')"
  exit $fail
fi
check "installed: nvidia-open-driver-G07-signed-kmp-cachyos" \
  quiet rpm -q nvidia-open-driver-G07-signed-kmp-cachyos
if [ "$order" = both-kernels ]; then
  check "installed: kernel-default" quiet rpm -q kernel-default
  check "no -kmp-default/-longterm" \
    quiet bash -c '! rpm -qa --qf "%{NAME}\n" | grep -qE -- "-kmp-(default|longterm)$"'
else
  check "no kernel-default/-longterm or their KMPs" \
    quiet bash -c '! rpm -qa --qf "%{NAME}\n" | grep -qE "^kernel-(default|longterm)$|-kmp-(default|longterm)$"'
fi
user=$(rpm -q --qf '%{VERSION}' nvidia-common-G07)
kmp=$(rpm -q --qf '%{VERSION}' nvidia-open-driver-G07-signed-kmp-cachyos); kmp=${kmp%%_k*}
check "KMP version $kmp = userspace $user" test "$kmp" = "$user"
uname_r=$(rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p' | sort -V | tail -1)
vm=$(modinfo -k "$uname_r" -F vermagic nvidia 2>/dev/null | cut -d' ' -f1)
check "modinfo nvidia: vermagic $vm = $uname_r" test "$vm" = "$uname_r"
check "no unsatisfied dependencies (rpm -Va)" \
  quiet bash -c '! rpm -Va --nofiles --nodigest --nosignature 2>&1 | grep -q "Unsatisfied"'
exit $fail
