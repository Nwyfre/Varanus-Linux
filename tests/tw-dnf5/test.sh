#!/bin/bash
# SPDX-License-Identifier: MIT
# dnf5 on Tumbleweed: removed Recommends, repo visibility, defaults, and zypper afterward.
#   docker run --rm -v "$PWD/tests/tw-dnf5:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Same local-repo setup as tests/recommends-update and tests/dnf-weak.
set -u
q() { "$@" >/dev/null 2>&1; }

# Stock zypp behaviour (the image turns recommends off).
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf
q zypper -n ref
q zypper -n in dnf5 dnf5-plugins rpm-build createrepo_c
echo "[version] -> $(dnf5 --version 2>/dev/null | head -1)"

echo "== defaults that matter on openSUSE"
dnf5 --dump-main-config 2>/dev/null \
  | grep -E '^(install_weak_deps|exclude_from_weak_autodetect|reposdir|installonlypkgs|installonly_limit|allow_vendor_change|best|clean_requirements_on_remove) ='

echo "== repos"
echo "[zypper repos] -> $(zypper -n lr 2>/dev/null | grep -c '| Yes')  enabled"
echo "[dnf5 repos]   -> $(dnf5 -q repo list 2>/dev/null | tail -n +2 | wc -l) enabled: $(dnf5 -q repo list 2>/dev/null | tail -n +2 | awk '{print $1}' | tr '\n' ' ')"
echo "[dnf5 sees TW packages, default reposdir] -> $(dnf5 -q repoquery --available --latest-limit 1 --qf '%{name}-%{version}\n' kernel-default 2>/dev/null | head -1)"
# Point dnf5 at zypp's repo files (does it parse them?).
mkdir -p /etc/dnf; printf '[main]\nreposdir=/etc/zypp/repos.d\n' > /etc/dnf/dnf.conf
echo "[dnf5 repos, reposdir=/etc/zypp/repos.d] -> $(dnf5 -q repo list 2>/dev/null | tail -n +2 | awk '{print $1}' | tr '\n' ' ')"
echo "[dnf5 sees TW packages, zypp reposdir] -> $(dnf5 -q repoquery --available --latest-limit 1 --qf '%{name}-%{version}\n' kernel-default 2>/dev/null | head -1)"
echo "[dnf5 distro-sync dry run vs Tumbleweed] -> $(dnf5 -q distro-sync --assumeno 2>&1 | grep -E -i 'nothing to do|problem|error|transaction summary|upgrad' | head -2 | tr '\n' ' ')"
echo "[dnf5 sees multiversion kernels as installonly] -> $(dnf5 -q repoquery --available --latest-limit 1 --provides kernel-default 2>/dev/null | grep -c 'multiversion(kernel)') provide(s) multiversion(kernel)"

# ---- local repos: meta Recommends leaf-a; v2 adds leaf-new; v3 changes nothing else
mkpkg() { # name version repo [spec lines]
  local n=$1 v=$2 repo=$3; shift 3
  mkdir -p /tmp/spec
  { printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: t\nLicense: MIT\nBuildArch: noarch\n' "$n" "$v"
    printf '%s\n' "$@"; printf '%%description\nt\n%%files\n'; } > "/tmp/spec/$n-$v.spec"
  q rpmbuild -bb --define "_rpmdir /repo/$repo" "/tmp/spec/$n-$v.spec"
}
for l in leaf-a leaf-new; do mkpkg "$l" 1 r1; done
mkpkg needy 1 r1 'Requires: leaf-a'
mkpkg meta 1 r1 'Recommends: leaf-a'
mkpkg meta 2 r2 'Recommends: leaf-a' 'Recommends: leaf-new'
mkpkg meta 3 r3 'Recommends: leaf-a' 'Recommends: leaf-new'
for r in r1 r2 r3; do q createrepo_c "/repo/$r"; done
# One repo file both tools read: zypp's dir, if dnf5 reads it; else also yum.repos.d.
for r in r1 r2 r3; do
  en=0; [ "$r" = r1 ] && en=1
  printf '[%s]\nname=%s\nbaseurl=file:///repo/%s\ngpgcheck=0\nenabled=%s\nautorefresh=1\n' "$r" "$r" "$r" "$en" > "/etc/zypp/repos.d/$r.repo"
done

st() { local o=""; for p in leaf-a leaf-new needy; do rpm -q "$p" >/dev/null 2>&1 && o="$o$p "; done; echo "${o:--}"; }
# Tumbleweed's repos stay enabled so the solves are realistic; only local packages change.
echo "== dnf5, defaults"
dnf5 -y install meta 2>&1 | grep -i -E 'error|problem' | head -3
q dnf5 -y install meta;                          echo "[dnf5 install meta] -> $(st)"
q dnf5 -y remove leaf-a;                         echo "[dnf5 remove leaf-a] -> $(st)"
q dnf5 -y --enable-repo=r2 upgrade meta;         echo "[dnf5 upgrade meta 1->2] -> $(st)"
q dnf5 -y --enable-repo=r2 distro-sync;          echo "[dnf5 distro-sync] -> $(st)"
echo "[zypp AutoInstalled lists leaf-new (pulled by dnf5)] -> $(grep -qx leaf-new /var/lib/zypp/AutoInstalled 2>/dev/null && echo yes || echo no)"
echo "[dnf5 reason for leaf-new] -> $(dnf5 -q repoquery --installed --qf '%{reason}\n' leaf-new 2>/dev/null | head -1)"

echo "== zypper afterwards (stock settings, recommends on)"
for r in r2 r3; do q zypper -n mr -e "$r"; done
q zypper -n ref
echo "[zypper up -D meta 2->3] -> would install: $(zypper -n up -D 2>/dev/null | sed -n '/NEW package/,/^$/p' | grep -v NEW | tr -s ' \n' ' ')"
echo "[zypper up -D, onlyRequires] -> would install: $(zypper -n --no-recommends up -D 2>/dev/null | sed -n '/NEW package/,/^$/p' | grep -v NEW | tr -s ' \n' ' ')"
echo "[zypper dup -D -> leaf-a back?] -> $(zypper -n dup -D 2>/dev/null | sed -n '/NEW package/,/^$/p' | grep -qw leaf-a && echo yes || echo no)"

echo "== dnf5 then needs leaf-a"
q dnf5 -y --enable-repo=r2 --enable-repo=r3 install needy; echo "[dnf5 install needy (Requires leaf-a)] -> $(st)"
