#!/bin/bash
# SPDX-License-Identifier: MIT
# Does kiwi-ng install the x86_64_v3 RPMs (varanus-needs-x86-64-v3-cpu, ananicy-cpp) from
# the published Varanus :Core and :Gaming x86_64_v3 repositories? kiwi drives zypper with
# its own zypp config and sets "arch" there only for --target-arch, so test both.
# Needs a host CPU with x86-64-v3, and --privileged (kiwi bind-mounts /dev, /proc, /sys
# into the image root). Downloads a few GB (the full profile installs varanus-gaming):
#   docker run --rm --privileged -v "$PWD/tests/kiwi-v3:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Mount a directory at /out to keep the kiwi logs.
set -uo pipefail
zypper -n -q in python3-kiwi kiwi-systemdeps-core >/dev/null || { echo "setup: kiwi install failed"; exit 1; }
echo "[setup] $(kiwi-ng --version)"
echo "[setup] loader: $(/lib64/ld-linux-x86-64.so.2 --help | grep -o 'x86-64-v[234] (supported, searched)' | tr '\n' ' ')"

# prepare <case> <profile> [kiwi global args...]: kiwi-ng system prepare into /work/<case>.
prepare() {
  local c=$1 profile=$2; shift 2
  local root=/work/$c log=/work/$c.log
  if kiwi-ng "$@" --profile "$profile" --logfile "$log" system prepare \
       --description /t --root "$root" >/dev/null 2>&1; then
    echo "[$c] prepare ok; installed:" \
      "$(rpm --root "$root" -q --qf '%{NAME}.%{ARCH} ' varanus-gaming varanus-needs-x86-64-v3-cpu ananicy-cpp 2>&1 | sed 's/package \(\S*\) is not installed/\1 MISSING/g')"
    echo "[$c] x86_64_v3 RPMs in root: $(rpm --root "$root" -qa --qf '%{ARCH}\n' | grep -c x86_64_v3)," \
      "x86_64: $(rpm --root "$root" -qa --qf '%{ARCH}\n' | grep -cx x86_64)"
  else
    echo "[$c] prepare FAILED; solver says:"
    grep -E "nothing provides|No provider|not found in package names|Problem:|unknown arch|Unsupported|KiwiArch|Error" "$log" \
      | sed 's/^.*\(nothing provides\|No provider\|Problem:\)/  \1/' | sort -u | head -5
  fi
  [[ -d /out ]] && cp "$log" /out/
  rm -rf "$root"
}

mkdir -p /work
prepare K1-native-full  full
prepare K2-target-x86_64-light light --target-arch x86_64
prepare K3-target-x86_64_v3-light light --target-arch x86_64_v3
