#!/bin/bash
# SPDX-License-Identifier: MIT
# Test varanus-unpattern on a Tumbleweed install with patterns, in a throwaway container.
# Run from the repo root after tools/local-build settings and unpattern:
#   docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/unpattern:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
set -uo pipefail
fail=0
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
installed() { rpm -q "$1" >/dev/null; }
# shellcheck disable=SC2329  # called indirectly via check
auto() { grep -qx "$1" /var/lib/zypp/AutoInstalled; }
# shellcheck disable=SC2329  # called indirectly via check
eq() { [ "$1" = "$2" ]; }
AUTO=/var/lib/zypp/AutoInstalled
unneeded() { LC_ALL=C zypper -n pa --unneeded 2>/dev/null | awk -F'|' '$1 ~ /^i/ {gsub(/ /,"",$3); print $3}' | sort -u; }
patterns() { rpm -q --whatprovides 'pattern()' --qf '%{NAME}\n' | sort; }
state() { echo "$(patterns | md5sum) $(md5sum <"$AUTO")"; }

# A desktop-like Tumbleweed install: recommends on, patterns installed.
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf
zypper -n -q ref >/dev/null
zypper -n -q in -t pattern enhanced_base fonts_opt x86_64_v3 >/dev/null || { echo "FAIL: pattern setup"; exit 1; }
zypper -n -q in rpm-build gawk >/dev/null || { echo "FAIL: rpm-build"; exit 1; }

# Two tiny local packages: one that requires a pattern, and a stand-in for our own patterns.
mkdir -p /tmp/rb
cat >/tmp/rb/blocker.spec <<'EOF'
Name: blocker
Version: 1
Release: 0
Summary: requires a pattern
License: MIT
BuildArch: noarch
Requires: patterns-fonts-fonts_opt
%description
test
%files
EOF
cat >/tmp/rb/patterns-varanus-test.spec <<'EOF'
Name: patterns-varanus-test
Version: 1
Release: 0
Summary: stand-in for a Varanus pattern
License: MIT
BuildArch: noarch
Provides: pattern() = varanus_test
%description
test
%files
EOF
for s in blocker patterns-varanus-test; do
  rpmbuild -bb --define "_topdir /tmp/rb" /tmp/rb/$s.spec >/dev/null 2>&1 || { echo "FAIL: rpmbuild $s"; exit 1; }
done
zypper -n -q --no-gpg-checks in /rpms/settings/varanus-settings-*.noarch.rpm \
  /rpms/unpattern/varanus-unpattern-*.noarch.rpm /tmp/rb/RPMS/noarch/*.rpm >/dev/null ||
  { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-unpattern varanus-settings | tr '\n' ' ')"
echo "      patterns: $(patterns | tr '\n' ' ')"
check "setup: stix-fonts auto-installed by fonts_opt" auto stix-fonts
U0=$(unneeded)

s0=$(state); out=$(varanus-unpattern 2>&1); rc=$?
check "dry run: exits non-zero because blocker requires a pattern" not eq "$rc" 0
check "dry run: names blocker" grep -q '^  blocker$' <<<"$out"
check "dry run: changes nothing" eq "$s0" "$(state)"
varanus-unpattern --apply >/dev/null 2>&1
check "--apply with blocker: changes nothing" eq "$s0" "$(state)"
zypper -n -q rm blocker >/dev/null

out=$(varanus-unpattern 2>&1); rc=$?
check "dry run: exits 0" eq "$rc" 0
check "dry run: lists patterns-fonts-fonts_opt" grep -q '^  patterns-fonts-fonts_opt$' <<<"$out"
check "dry run: doesn't list patterns-varanus-test" not grep -q 'patterns-varanus-test' <<<"$out"
check "dry run: doesn't list the glibc hwcaps pattern" not grep -q 'patterns-glibc-hwcaps' <<<"$out"
check "dry run: changes nothing" eq "$s0" "$(state)"

sleep 300 & echo $! >/run/zypp.pid
varanus-unpattern --apply >/dev/null 2>&1; rc=$?
check "--apply while zypper's lock is held: fails" not eq "$rc" 0
check "--apply while zypper's lock is held: changes nothing" eq "$s0" "$(state)"
kill %1; : >/run/zypp.pid

out=$(varanus-unpattern --apply 2>&1); rc=$?
check "--apply: exits 0" eq "$rc" 0 || echo "$out"
check "--apply: only the hwcaps pattern and patterns-varanus-test left" eq "$(patterns | tr '\n' ' ')" "patterns-glibc-hwcaps-x86_64_v3 patterns-varanus-test "
check "--apply: stix-fonts still installed" installed stix-fonts
check "--apply: stix-fonts no longer auto-installed" not auto stix-fonts
check "--apply: unneeded list unchanged" eq "$U0" "$(unneeded)"
check "--apply: backup of AutoInstalled kept" compgen -G '/var/lib/varanus-unpattern/AutoInstalled.*' >/dev/null
kept=$(cat /var/lib/varanus-unpattern/kept.* 2>/dev/null)
check "--apply: kept list has stix-fonts" grep -qx stix-fonts <<<"$kept"
check "--apply: kept list has chrony (second pass)" grep -qx chrony <<<"$kept"
echo "      kept $(grep -c . <<<"$kept") packages"
# zypper drops the removed pattern packages (and their pattern: entries) itself.
check "--apply: auto flag of packages not kept or removed untouched" eq \
  "$(grep -v '^#' /var/lib/varanus-unpattern/AutoInstalled.* | grep -vxF -f <(echo "$kept") |
     grep -Ev '^pattern(s-|:)' | sort)" \
  "$(grep -v '^#' "$AUTO" | grep -Ev '^pattern(s-|:)' | sort)"

zypper -n -q in tree >/dev/null
check "after another zypper commit: stix-fonts still user-installed" not auto stix-fonts
check "after another zypper commit: unneeded list unchanged" eq "$U0" "$(unneeded)"
out=$(varanus-unpattern 2>&1)
check "rerun: nothing to do" grep -q 'No pattern packages installed' <<<"$out"

[ $fail -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fail
