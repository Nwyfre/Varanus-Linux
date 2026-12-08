#!/bin/bash
# SPDX-License-Identifier: MIT
# How can a package refuse a CPU below its x86-64 level? Two mechanisms, in a throwaway
# Tumbleweed container (run on an x86-64-v3 host, not v4: an x86_64_v4 package then
# stands in for an x86_64_v3 package on an older CPU).
#   A. A failing Lua %pretrans in one package: what happens to that package, to a package
#      that requires it, and to an unrelated package in the same zypper transaction?
#   B. RPM arch x86_64_v4: do rpm and zypper refuse it, and what do they say?
#   C. Requires: namespace:modalias(cpu:...) (what Tumbleweed's x86_64_v3 hwcaps pattern
#      supplements on): the v3 feature list, and the v4 one (AVX-512, absent on the host).
# Run: docker run --rm -v "$PWD/tests/cpu-check:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Results: docs/research/cpu-check.md
set -uo pipefail
zypper -n -q in --no-recommends rpm-build createrepo_c >/dev/null 2>&1 || { echo "setup failed"; exit 1; }
echo "[setup] rpm $(rpm -q --qf '%{VERSION}' rpm), libzypp $(rpm -q --qf '%{VERSION}' libzypp)," \
  "rpm install arch $(rpm --eval '%{_host_cpu}') / $(rpm --showrc | sed -n 's/^install arch *: //p')"

mk() {   # mk NAME ARCH [extra spec lines...]
  local name=$1 arch=$2; shift 2
  mkdir -p /b/SPECS
  {
    printf 'Name: %s\nVersion: 1\nRelease: 1\nSummary: test\nLicense: MIT\n' "$name"
    printf '%s\n' "$@"
    printf '%%description\ntest\n%%files\n'
  } >/b/SPECS/"$name".spec
  rpmbuild -bb --quiet --define "_topdir /b" --target "$arch" /b/SPECS/"$name".spec >/dev/null 2>&1 \
    || echo "[build] $name failed"
}
refuse='%pretrans -p <lua>
error("refused: this CPU is not x86-64-v3", 0)'
mk refuse noarch "$refuse"
mk needs-refuse noarch "Requires: refuse"
mk plain noarch
mk v4pkg x86_64_v4
mk v3pkg x86_64_v3
# Kernel CPU feature numbers (hex) as in patterns-glibc-hwcaps-x86_64_v3, and for v4
# AVX512F/DQ/CD/BW/VL (9*32+16, +17, +28, +30, +31).
v3feat='*0080*0089*008C*008D*0093*0094*0096*0097*009B*009C*009D*00C0*00C5*0123*0125*0128*'
v4feat='*0130*0131*013C*013E*013F*'
mk modv3 noarch "Requires: namespace:modalias(cpu:type%3Ax86*%3Afeature%3A$v3feat)"
mk modv4 noarch "Requires: namespace:modalias(cpu:type%3Ax86*%3Afeature%3A$v4feat)"
createrepo_c -q /b/RPMS
zypper -n -q ar -G -p 1 /b/RPMS local
zypper -n -q ref >/dev/null

state() { for p in refuse needs-refuse plain v4pkg v3pkg modv3 modv4; do rpm -q "$p" >/dev/null 2>&1 && printf '%s ' "$p"; done; echo; }
clean() { local p; for p in refuse needs-refuse plain v4pkg v3pkg modv3 modv4; do rpm -e --nodeps "$p" >/dev/null 2>&1; done; true; }

for single in 1 0; do
  echo "== ZYPP_SINGLE_RPMTRANS=$single"
  clean
  ZYPP_SINGLE_RPMTRANS=$single zypper -n in refuse >/tmp/o 2>&1; rc=$?
  echo "[A1 refuse alone] -> zypper rc=$rc, installed: $(state)"
  grep -m2 -i 'refused\|error' /tmp/o | sed 's/^/    /'
  clean
  ZYPP_SINGLE_RPMTRANS=$single zypper -n in needs-refuse plain >/tmp/o 2>&1; rc=$?
  echo "[A2 needs-refuse + plain] -> zypper rc=$rc, installed: $(state)"
  grep -m3 -i 'refused\|error\|abort' /tmp/o | sed 's/^/    /'
done
clean
rpm -i /b/RPMS/noarch/refuse-1-1.noarch.rpm /b/RPMS/noarch/plain-1-1.noarch.rpm >/tmp/o 2>&1; rc=$?
echo "[A3 rpm -i refuse plain] -> rpm rc=$rc, installed: $(state)"; sed 's/^/    /' /tmp/o | head -3

clean
zypper -n in v3pkg >/dev/null 2>&1; echo "[B0 x86_64_v3 package via zypper] -> rc=$?, installed: $(state)"
clean
zypper -n in v4pkg >/tmp/o 2>&1; rc=$?
echo "[B1 x86_64_v4 package via zypper] -> rc=$rc, installed: $(state)"; grep -m2 -i 'v4pkg\|not found\|arch' /tmp/o | sed 's/^/    /'
rpm -i /b/RPMS/x86_64_v4/v4pkg-1-1.x86_64_v4.rpm >/tmp/o 2>&1; rc=$?
echo "[B2 x86_64_v4 package via rpm -i] -> rc=$rc, installed: $(state)"; sed 's/^/    /' /tmp/o | head -2

clean
zypper -n in modv3 >/tmp/o 2>&1; rc=$?
echo "[C1 Requires modalias v3 via zypper] -> rc=$rc, installed: $(state)"; grep -m2 -i 'nothing provides\|problem' /tmp/o | sed 's/^/    /'
clean
zypper -n in modv4 >/tmp/o 2>&1; rc=$?
echo "[C2 Requires modalias v4 via zypper] -> rc=$rc, installed: $(state)"; grep -m2 -i 'nothing provides\|problem' /tmp/o | sed 's/^/    /'
clean
rpm -i /b/RPMS/noarch/modv3-1-1.noarch.rpm >/tmp/o 2>&1; rc=$?
echo "[C3 Requires modalias v3 via rpm -i] -> rc=$rc, installed: $(state)"; sed 's/^/    /' /tmp/o | head -2
