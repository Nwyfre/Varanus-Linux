#!/bin/bash
# SPDX-License-Identifier: MIT
# Does a vendor preset enable scx.service, whatever the install order? (docs/research/sched-ext.md)
# Run: docker run --rm -v "$PWD/tests/sched-ext:/t:ro" opensuse/tumbleweed bash /t/test.sh
# `systemctl preset` works offline (no running systemd needed), so a plain container suffices.
set -u
zypper -n -q --gpg-auto-import-keys refresh >/dev/null 2>&1
zypper -n -q in rpm-build systemd >/dev/null 2>&1

echo "== scx facts:"
zypper -n -q in scx >/dev/null 2>&1
rpm -q scx | sed 's/^/  /'
grep '^SCX_SCHEDULER=' /etc/default/scx | sed 's/^/  \/etc\/default\/scx: /'
rpm -qf /etc/default/scx --qf '  /etc/default/scx owned by %{NAME}\n'
for b in scx_loader scxctl; do [[ -e /usr/bin/$b ]] && echo "  /usr/bin/$b present" || echo "  /usr/bin/$b missing"; done
grep -h scx /usr/lib/systemd/system-preset/* /etc/systemd/system-preset/* 2>/dev/null | sed 's/^/  preset line: /'
echo "  scx.service after plain install: $(systemctl is-enabled scx.service 2>&1)"
zypper -n -q rm scx >/dev/null 2>&1

# Test package: ships "enable scx.service" in a preset; with TRIGGER=1 also re-applies the
# preset when scx and this package are both freshly installed (no upgrades involved).
mk() { # mk <version> <trigger 0|1>
  local top=/tmp/rb-$1-$2
  mkdir -p "$top/SPECS"
  cat > "$top/SPECS/p.spec" <<EOF
Name: presettest
Version: $1
Release: 0
Summary: t
License: MIT
BuildArch: noarch
%description
t
%install
mkdir -p %{buildroot}/usr/lib/systemd/system-preset
echo "enable scx.service" > %{buildroot}/usr/lib/systemd/system-preset/80-varanus.preset
%files
/usr/lib/systemd/system-preset/80-varanus.preset
EOF
  if [[ $2 == 1 ]]; then cat >> "$top/SPECS/p.spec" <<'EOF'
%triggerin -- scx
if [ "$1" -eq 1 ] && [ "$2" -eq 1 ]; then systemctl preset scx.service >/dev/null 2>&1 || :; fi
EOF
  fi
  rpmbuild -bb --define "_topdir $top" "$top/SPECS/p.spec" >/dev/null 2>&1
  find "$top/RPMS" -name '*.rpm'
}
P1=$(mk 1 0); P2=$(mk 1 1); P3=$(mk 2 1)
reset() { zypper -n -q rm scx presettest >/dev/null 2>&1; rm -f /etc/systemd/system/*/scx.service; }
zin() { zypper -n -q in --allow-unsigned-rpm "$@" >/dev/null 2>&1; }
st() { echo "  [$1] -> $(systemctl is-enabled scx.service 2>&1)"; }

echo "== preset only (no trigger):"
reset; zin "$P1"; zin scx;           st "preset pkg first, then scx"
reset; zin scx;   zin "$P1";         st "scx first, then preset pkg"
reset; zin scx "$P1"; st "both in one transaction"

echo "== preset + %triggerin -- scx (\$1==1 && \$2==1):"
reset; zin "$P2"; zin scx;           st "preset pkg first, then scx"
reset; zin scx;   zin "$P2";         st "scx first, then preset pkg"
reset; zin scx "$P2";                st "both in one transaction"
echo "== user choice survives (trigger variant):"
reset; zin scx "$P2"; systemctl disable scx.service >/dev/null 2>&1; st "user disabled"
zypper -n -q in -f scx >/dev/null 2>&1;            st "after scx reinstall/upgrade"
zin "$P3";                                         st "after preset pkg upgrade"
