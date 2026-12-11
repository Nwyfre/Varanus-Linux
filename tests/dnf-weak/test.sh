#!/bin/bash
# SPDX-License-Identifier: MIT
# Does dnf5's exclude_from_weak_autodetect make a removed Recommends stick on upgrade?
# Same setup as tests/recommends-update (zypper). Run in OpenMandriva ROME (dnf5):
#   docker run --rm -v "$PWD/tests/dnf-weak:/t:ro" openmandriva/minimal:rolling bash /t/test.sh
set -u
q() { "$@" >/dev/null 2>&1; }

q dnf -y distro-sync
q dnf -y install rpm-build createrepo_c
echo "dnf: $(dnf --version 2>/dev/null | head -1)"
dnf --dump-main-config 2>/dev/null | grep -E '^(install_weak_deps|exclude_from_weak)'

mkpkg() { # name version repo [extra spec lines]
  local n=$1 v=$2 repo=$3; shift 3
  mkdir -p /tmp/spec
  {
    printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: t\nLicense: MIT\nBuildArch: noarch\n' "$n" "$v"
    printf '%s\n' "$@"
    printf '%%description\nt\n%%files\n'
  } > "/tmp/spec/$n-$v.spec"
  q rpmbuild -bb --define "_rpmdir /repo/$repo" "/tmp/spec/$n-$v.spec"
}
for l in leaf-a leaf-new; do mkpkg "$l" 1 r1; done
mkpkg needy 1 r1 'Requires: leaf-a'
mkpkg meta 1 r1 'Recommends: leaf-a'
mkpkg meta 2 r2 'Recommends: leaf-a' 'Recommends: leaf-new'
q createrepo_c /repo/r1; q createrepo_c /repo/r2

cat > /etc/yum.repos.d/t.repo <<'EOF'
[r1]
name=r1
baseurl=file:///repo/r1
gpgcheck=0
[r2]
name=r2
baseurl=file:///repo/r2
gpgcheck=0
enabled=0
EOF

st() { for p in leaf-a leaf-new needy; do rpm -q "$p" >/dev/null 2>&1 && printf '%s ' "$p"; done; echo; }

run() { # label, extra dnf options
  local label=$1; shift
  q rpm -e meta leaf-a leaf-new needy
  q dnf -y "$@" install meta
  printf '%-34s after install meta: %s\n' "$label" "$(st)"
  q dnf -y remove leaf-a
  printf '%-34s after remove leaf-a: %s\n' "$label" "$(st)"
  q dnf -y "$@" --enablerepo=r2 upgrade
  printf '%-34s after upgrade to meta 2: %s\n' "$label" "$(st)"
  q dnf -y "$@" --enablerepo=r2 install needy
  printf '%-34s after install needy (Requires leaf-a): %s\n' "$label" "$(st)"
}
run "autodetect on (default)"
run "autodetect off" --setopt=exclude_from_weak_autodetect=0
