#!/bin/bash
# SPDX-License-Identifier: MIT
# dnf5 on Tumbleweed: repos, defaults, removed Recommends, new Supplements, zypper afterward.
#   docker run --rm -v "$PWD/tests/tw-dnf5:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Same local-repo setup as tests/recommends-update and tests/dnf-weak.
set -u
q() { "$@" >/dev/null 2>&1; }
summ() { sed -n -e '/Nothing to do/p' -e '/[Pp]roblem/p' -e '/^Transaction Summary/,/^$/p' -e '/^After this operation/p' | tr -s ' \n' ' '; }
new() { sed -n '/NEW package/,/^$/p' | grep -v NEW | tr -s ' \n' ' '; }

# Stock zypp behaviour (the image turns recommends off).
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf
q zypper -n ref
q zypper -n dup
q zypper -n in dnf5 dnf5-plugins rpm-build createrepo_c
echo "[version] -> $(dnf5 --version 2>/dev/null | head -1)"

echo "== defaults that matter on openSUSE"
dnf5 --dump-main-config 2>/dev/null \
  | grep -E '^(install_weak_deps|exclude_from_weak_autodetect|reposdir|installonlypkgs|installonly_limit|allow_vendor_change|best|clean_requirements_on_remove|pkg_gpgcheck|repo_gpgcheck) ='

echo "== repos"
echo "[dnf5 repos, stock] -> $(dnf5 -q repo list 2>/dev/null | tail -n +2 | wc -l) enabled"
# Pointing reposdir at /etc/zypp/repos.d parses zypp's files, but they have no gpgkey= and
# dnf5 defaults to repo_gpgcheck=1, so every load fails until a key is added per repo.
mkdir -p /etc/dnf; printf '[main]\nreposdir=/etc/zypp/repos.d\n' > /etc/dnf/dnf.conf
echo "[reposdir=/etc/zypp/repos.d, no gpgkey] -> $(dnf5 -y makecache 2>&1 | grep -o -m1 -E 'GPG signature verification error[^.]*|Metadata cache created')"
rm /etc/dnf/dnf.conf
# Tumbleweed's own dnf repo files (Required by patterns-microos-base-dnf5).
q zypper -n in rpm-repos-openSUSE-Tumbleweed
echo "[rpm-repos-openSUSE-Tumbleweed files] -> $(rpm -ql rpm-repos-openSUSE-Tumbleweed | grep '\.repo$' | xargs -n1 basename | tr '\n' ' ')"
echo "[its oss repo file]"; sed 's/^/    /' /etc/yum.repos.d/opensuse-tumbleweed-oss.repo
echo "[dnf5 makecache] -> $(dnf5 -y makecache 2>&1 | tail -1)"
echo "[dnf5 repos] -> $(dnf5 -q repo list 2>/dev/null | tail -n +2 | awk '{print $1}' | tr '\n' ' ')"
echo "[dnf5 sees kernel-default] -> $(dnf5 -q repoquery --available --latest-limit 1 --qf '%{name}-%{version}-%{release}\n' kernel-default 2>/dev/null | head -1)"
echo "[kernel-default provides multiversion(kernel)] -> $(dnf5 -q repoquery --available --latest-limit 1 --provides kernel-default 2>/dev/null | grep -c 'multiversion(kernel)')"
echo "[dnf5 distro-sync dry run vs Tumbleweed] -> $(dnf5 distro-sync --assumeno 2>&1 | summ)"
echo "[dnf5 install 'pattern() = kde' dry run] -> $(dnf5 install --assumeno 'pattern() = kde' 2>&1 | summ)"

# ---- local repos, one package set per pass: prefix a (autodetect off), b (on, the default),
# c (installed by zypper with onlyRequires, as Agama does on Varanus, then dnf5 takes over)
# meta Recommends leaf-a; v2 adds Recommends leaf-new. needy Requires leaf-a.
# hwpat stands in for patterns-glibc-hwcaps-x86_64_v3. r2 brings NEW packages that Supplement
# (<lib> = <version> and hwpat), like Tumbleweed's libfoo-x86-64-v3: libup-v3 arrives with a
# libup update (the usual case), libold-v3 for a libold that does not change.
mkpkg() { # name version repo [spec lines]
  local n=$1 v=$2 repo=$3; shift 3
  mkdir -p /tmp/spec
  { printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: t\nLicense: MIT\nBuildArch: noarch\n' "$n" "$v"
    printf '%s\n' "$@"; printf '%%description\nt\n%%files\n'; } > "/tmp/spec/$n-$v.spec"
  q rpmbuild -bb --define "_rpmdir /repo/$repo" "/tmp/spec/$n-$v.spec"
}
for p in a b c; do
  for l in leaf-a leaf-new libup libold hwpat; do mkpkg "$p$l" 1 r1; done
  mkpkg "${p}needy" 1 r1 "Requires: ${p}leaf-a"
  mkpkg "${p}meta" 1 r1 "Recommends: ${p}leaf-a"
  mkpkg "${p}meta" 2 r2 "Recommends: ${p}leaf-a" "Recommends: ${p}leaf-new"
  mkpkg "${p}libup" 2 r2
  mkpkg "${p}libup-v3" 2 r2 "Supplements: (${p}libup = 2 and ${p}hwpat)"
  mkpkg "${p}libold-v3" 1 r2 "Supplements: (${p}libold = 1 and ${p}hwpat)"
  mkpkg "${p}meta" 3 r3 "Recommends: ${p}leaf-a" "Recommends: ${p}leaf-new"
done
for r in r1 r2 r3; do q createrepo_c "/repo/$r"; done
# The same unsigned repo files for both tools (gpgcheck alone leaves dnf5's repo_gpgcheck on).
for r in r1 r2 r3; do
  en=0; [ "$r" = r1 ] && en=1
  printf '[%s]\nname=%s\nbaseurl=file:///repo/%s\ngpgcheck=0\nrepo_gpgcheck=0\nenabled=%s\nautorefresh=1\n' "$r" "$r" "$r" "$en" \
    | tee "/etc/zypp/repos.d/$r.repo" > "/etc/yum.repos.d/$r.repo"
done

st() { # prefix
  local o="" x; x=$(rpm -q --qf '%{version}' "${1}meta" 2>/dev/null) && o="meta$x: "
  for x in leaf-a leaf-new libup-v3 libold-v3 needy; do rpm -q "$1$x" >/dev/null 2>&1 && o="$o$x "; done; echo "${o:--}"; }
# Tumbleweed's repos stay enabled so the solves are realistic; only local packages change.
run() { # prefix autodetect
  local p=$1 d=(dnf5 -y --setopt=exclude_from_weak_autodetect="$2")
  echo "== dnf5, exclude_from_weak_autodetect=$2"
  q "${d[@]}" install "${p}meta" "${p}libup" "${p}libold" "${p}hwpat"; echo "[install meta libup libold hwpat] -> $(st "$p")"
  q "${d[@]}" remove "${p}leaf-a";                 echo "[remove leaf-a] -> $(st "$p")"
  "${d[@]}" --enable-repo=r2 upgrade 2>&1 | grep -E -i 'problem|error' | head -3
                                                   echo "[upgrade (r2: meta 2, libup 2, new -v3 libs)] -> $(st "$p")"
  q "${d[@]}" --enable-repo=r2 distro-sync;        echo "[distro-sync] -> $(st "$p")"
}
run a 0
run b 1
q dnf5 -y --enable-repo=r2 install blibold-v3;   echo "[install libold-v3 by hand] -> $(st b)"
echo "[zypp AutoInstalled lists leaf-new (pulled by dnf5)] -> $(grep -qx bleaf-new /var/lib/zypp/AutoInstalled 2>/dev/null && echo yes || echo no)"
echo "[dnf5 reason for leaf-new] -> $(dnf5 -q repoquery --installed --qf '%{reason}\n' bleaf-new 2>/dev/null | head -1)"

echo "== zypper --no-recommends install, then dnf5 (defaults)"
q zypper -n in --no-recommends cmeta clibup clibold chwpat
echo "[zypper onlyRequires install] -> $(st c)"
echo "[dnf5 reason for cmeta] -> $(dnf5 -q repoquery --installed --qf '%{reason}\n' cmeta 2>/dev/null | head -1)"
q dnf5 -y --enable-repo=r2 upgrade;              echo "[dnf5 upgrade (r2)] -> $(st c)"

echo "== zypper afterwards (stock settings, recommends on)"
for r in r2 r3; do q zypper -n mr -e "$r"; done
q zypper -n ref
echo "[zypper sees dnf5's installs] -> $(zypper -n se -i bleaf-new bmeta 2>/dev/null | grep -c '^i')"
echo "[zypper up -D (bmeta 2->3)] -> would install: $(zypper -n up -D 2>/dev/null | new)"
echo "[zypper up -D, onlyRequires] -> would install: $(zypper -n up --no-recommends -D 2>/dev/null | new)"
echo "[zypper dup -D] -> would install: $(zypper -n dup -D 2>/dev/null | new)"
echo "[zypper inr -D] -> would install: $(zypper -n inr -D 2>/dev/null | new)"

echo "== dnf5 then needs leaf-a"
q dnf5 -y --enable-repo=r2 --enable-repo=r3 install bneedy; echo "[dnf5 install needy (Requires leaf-a)] -> $(st b)"
