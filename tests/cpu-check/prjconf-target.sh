#!/bin/bash
# SPDX-License-Identifier: MIT
# Can the RPM-arch x86_64_v3 build settings live in a prjconf instead of each spec?
# Builds a small spec with no #! lines against tumbleweed.conf + obs/core.prjconf + the
# planned block below, with %_repository defined as the OBS backend does.
# Also checks which %ifarch tests still match when the target is x86_64_v3.
# Run: tools/tw --build bash /work/tests/cpu-check/prjconf-target.sh
set -uo pipefail
TW_REPO=https://download.opensuse.org/tumbleweed/repo/oss/
w=/tmp/prjconf-target; rm -rf "$w"; mkdir -p "$w/src"
conf=$w/dist.conf
{
  cat /usr/lib/build/configs/tumbleweed.conf
  echo '%define _repository x86_64_v3'
  cat /work/obs/core.prjconf
  cat <<'EOF'
%if "%_repository" == "x86_64_v3"
%ifarch x86_64
Target: x86_64_v3-linux
Support: !post-build-checks
Constraint: hardware:cpu:flag x86-64-v3
%endif
%endif
EOF
} > "$conf"

cat > "$w/src/prjconf-probe.spec" <<'EOF'
Name:           prjconf-probe
Version:        1
Release:        0
Summary:        prjconf target probe
License:        MIT
BuildRequires:  gcc
%ifarch x86_64
Requires:       ifarch-x86_64-matched
%endif
%ifarch %{x86_64}
Requires:       ifarch-macro-x86_64-matched
%endif
%ifarch x86_64_v3
Requires:       ifarch-x86_64_v3-matched
%endif

%description
probe

%prep
%setup -q -c -T
echo 'int main(void){return 0;}' > p.c

%build
echo "probe: _target_cpu=%{_target_cpu} _arch=%{_arch} x86_64-macro=%{?x86_64} optflags=%{optflags}"
gcc %{optflags} -o prjconf-probe p.c

%install
install -Dm0755 prjconf-probe %{buildroot}%{_bindir}/prjconf-probe

%files
%{_bindir}/prjconf-probe
EOF

root=/var/tmp/build-root/prjconf-probe
cd "$w/src" || exit 1
# ExclusiveArch as kernel-cachyos has it, and with the %{x86_64} macro list
for ea in 'x86_64' '%{x86_64}'; do
  sed "s/^License:.*/&\nExclusiveArch:  $ea/" prjconf-probe.spec > ea.spec
  if build --clean --root "$root" --dist "$conf" --repository "$TW_REPO" ea.spec >"$w/ea.log" 2>&1; then
    echo "[ExclusiveArch: $ea] -> builds"
  else
    echo "[ExclusiveArch: $ea] -> FAILS: $(grep -m1 -i "architecture" "$w/ea.log" | sed 's/^\[ *[0-9]*s\] //')"
  fi
done
# noarch packages get the same --target: they must still come out noarch
sed -e "s/^License:.*/&\nBuildArch:      noarch/" -e '/^BuildRequires:/d' -e '/gcc /d' \
    -e 's|install -Dm0755 prjconf-probe|install -Dm0644 p.c|' prjconf-probe.spec > ea.spec
if build --clean --root "$root" --dist "$conf" --repository "$TW_REPO" ea.spec >"$w/ea.log" 2>&1; then
  echo "[BuildArch: noarch] -> $(find "$root/home/abuild/rpmbuild/RPMS" -name '*.rpm' -printf '%f ')"
else
  echo "[BuildArch: noarch] -> FAILS: $(grep -m1 -i "error" "$w/ea.log" | sed 's/^\[ *[0-9]*s\] //')"
fi
rm -f ea.spec
if build --clean --root "$root" --dist "$conf" --repository "$TW_REPO" prjconf-probe.spec >"$w/log" 2>&1; then
  echo "[build] -> succeeded"
else
  echo "[build] -> FAILED"; tail -5 "$w/log"
fi
grep -E "build target is|probe: " "$w/log" | grep -v "^\[ *[0-9]*s\] + echo" | sed 's/^\[ *[0-9]*s\] /  /' | cut -c1-160
echo "[post-build-checks in build root] -> $(chroot "$root" rpm -q post-build-checks 2>&1 | tail -1)"
echo "[queryconfig constraint] -> $(/usr/lib/build/queryconfig --dist "$conf" --archpath x86_64 constraint 2>&1)"
find "$root/home/abuild/rpmbuild/RPMS" -name '*.rpm' ! -name '*debug*' | while read -r f; do
  echo "[rpm] -> $(basename "$f"): requires $(rpm -qp --requires "$f" 2>/dev/null | grep -o 'ifarch-[^ ]*' | xargs)"
done
