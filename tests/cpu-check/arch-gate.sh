#!/bin/bash
# SPDX-License-Identifier: MIT
# Hard gate by RPM arch x86_64_v3: what does zypper say on a CPU below v3, and does a
# marker capability (varanus-needs-x86-64-v3-cpu) make that error readable?
# Run: docker run --rm -v "$PWD/tests/cpu-check:/t:ro" opensuse/tumbleweed bash /t/arch-gate.sh
# "Old CPU" is simulated with "arch = x86_64" in /etc/zypp/zypp.conf.d (docs/research/cpu-check.md).
zypper -n -q in rpm-build createrepo_c >/dev/null 2>&1 || { echo "setup failed"; exit 1; }
top=/tmp/rpmbuild repo=/tmp/repo; mkdir -p "$repo"

mkpkg() { # name target "extra spec lines"
  cat > "/tmp/$1.spec" <<EOF
Name: $1
Version: 1
Release: 0
Summary: arch gate test
License: MIT
$3
%description
test
%files
EOF
  rpmbuild -bb -D "_topdir $top" ${2:+--target "$2"} "/tmp/$1.spec" >/dev/null 2>&1
}
mkpkg varanus-needs-x86-64-v3-cpu x86_64_v3
mkpkg ananicy-cpp x86_64_v3
mkpkg varanus-cpu-check "" "BuildArch: noarch"
mkpkg meta-marker "" $'BuildArch: noarch\nRequires: varanus-needs-x86-64-v3-cpu\nRequires: ananicy-cpp'
mkpkg meta-plain "" $'BuildArch: noarch\nRequires: ananicy-cpp'
mkpkg meta-reorder "" $'BuildArch: noarch\nRequires: ananicy-cpp\nRequires: varanus-needs-x86-64-v3-cpu'
# C: the v3 packages only required once the marker is in
mkpkg meta-cond "" $'BuildArch: noarch\nRequires: varanus-needs-x86-64-v3-cpu\nRequires: (ananicy-cpp if varanus-needs-x86-64-v3-cpu)'
# D: the noarch meta requires one v3 helper that carries the v3 dependencies
mkpkg meta-chain-v3 x86_64_v3 $'Requires: ananicy-cpp'
mkpkg meta-chain "" $'BuildArch: noarch\nRequires: meta-chain-v3'
find "$top/RPMS" -name '*.rpm' -exec cp {} "$repo" \;
echo "== built: $(find "$repo" -name '*.rpm' -printf '%f ')"
createrepo_c -q "$repo" && zypper -q ar -G -f "file://$repo" local && zypper -q ref >/dev/null 2>&1

problems() { "$@" 2>&1 | grep -E "^Problem|nothing provides|not found|No provider|installable" | sed 's/^/      /'; }
case_() { # label, then the zypper command (dry run)
  local label=$1; shift
  if "$@" >/dev/null 2>&1; then echo "  [$label] -> resolves"; else echo "  [$label] -> FAILS:"; problems "$@"; fi
}
cases() {
  case_ "in meta-marker" zypper -n in -D meta-marker
  case_ "in meta-plain"  zypper -n in -D meta-plain
  case_ "in meta-reorder" zypper -n in -D meta-reorder
  case_ "in meta-cond (C)" zypper -n in -D meta-cond
  case_ "in meta-chain (D)" zypper -n in -D meta-chain
  case_ "in ananicy-cpp" zypper -n in -D ananicy-cpp
  case_ "in varanus-cpu-check" zypper -n in -D varanus-cpu-check
}
echo "== native arch (host CPU, v3 or newer):"; cases
echo "  [meta-cond (C) installs] -> $(zypper -n in -D meta-cond 2>&1 | awk '/NEW package/{f=1;next} /^$/{f=0} f' | xargs)"
mkdir -p /etc/zypp/zypp.conf.d; printf '[main]\narch = x86_64\n' > /etc/zypp/zypp.conf.d/90-arch.conf
echo "== arch = x86_64 (CPU below v3):"; cases
