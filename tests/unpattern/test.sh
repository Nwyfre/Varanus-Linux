#!/bin/bash
# SPDX-License-Identifier: MIT
# What an "unpattern" helper must handle on an existing Tumbleweed install
# (docs/research/unpattern.md). Run:
#   docker run --rm -v "$PWD/tests/unpattern:/t:ro" opensuse/tumbleweed bash /t/test.sh
# 1. Do a pattern's contents become "unneeded" once the pattern package is removed?
# 2. Which ways of clearing the autoinstalled flag work?
# 3. Does any non-pattern package require a pattern package?

rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf   # behave like a desktop install
AI=/var/lib/zypp/AutoInstalled
zypper -n -q refresh >/dev/null 2>&1
unneeded() { zypper -n -q pa --unneeded 2>/dev/null | awk -F'|' 'NR>2 {gsub(/ /,"",$3); print $3}' | sort -u; }
isauto() { grep -qx "$1" "$AI" && echo auto || echo user; }

echo "== 3. non-pattern packages that require a pattern (repo-oss metadata)"
zypper -n -q in libsolv-tools gawk >/dev/null 2>&1
SOLV=/var/cache/zypp/solv/repo-oss/solv
# Capabilities provided by pattern packages (pattern() = x, patterns-* names), and
# every name in each non-pattern package's Requires (rich deps: all tokens).
dumpsolv "$SOLV" | awk '
  /^solvable:name: / { name=$2; sec=""; next }
  /^solvable:/       { sec=$0; next }
  /^  /              { line=$0; sub(/^ +/,"",line)
                       if (sec=="solvable:provides:" && name ~ /^patterns-/) { split(line,a," "); pcap[a[1]]=1 }
                       if (sec ~ /^solvable:(requires|prereq|requires_pre):/ && name !~ /^pattern(s-|:)/) {
                         gsub(/[()]/," ",line); req[name]=req[name] " " line } }
  END { n=0
        for (p in pcap) if (p ~ /^pattern$/) delete pcap[p]
        for (p in req) { m=split(req[p], r, " "); for (i=1;i<=m;i++) {
          c=r[i]; if (c=="pattern" && r[i+1]=="=" ) c="pattern() = " r[i+2]
          if ((c in pcap) || (c ~ /^patterns-/)) { print "   " p " requires " c; n++ } } }
        print "  [non-pattern requires pattern] -> " n " hits" }' | sort

echo "== setup: install patterns enhanced_base + fonts_opt with recommends"
zypper -n -q in -t pattern enhanced_base fonts_opt >/dev/null 2>&1
PATS=$(rpm -qa --qf '%{NAME}\n' 'patterns-*' | sort)
echo "  installed pattern packages: $(echo "$PATS" | tr '\n' ' ')"
echo "  AutoInstalled lines: $(grep -vc '^#' "$AI")"
for p in stix-fonts adobe-sourcecodepro-fonts; do echo "  $p: $(rpm -q --qf '%{NAME}' "$p") $(isauto "$p")"; done
U0=$(unneeded); echo "  unneeded before removal: $(echo "$U0" | grep -c .)"

echo "== 1. remove pattern packages (zypper rm, no clean-deps)"
zypper -n rm -D -t pattern enhanced_base fonts_opt 2>&1 | awk '/REMOVED/{f=1;next} /^$/{f=0} f' | sed 's/^/  dry-run removes: /'
# shellcheck disable=SC2086
zypper -n -q rm $PATS >/dev/null 2>&1
echo "  pattern packages left: $(rpm -qa 'patterns-*' | wc -l)"
U1=$(unneeded); NEW=$(comm -13 <(echo "$U0") <(echo "$U1"))
echo "  [newly unneeded after pattern removal] -> $(echo "$NEW" | grep -c .) packages"
for p in stix-fonts adobe-sourcecodepro-fonts; do
  echo "$NEW" | grep -qx "$p" && echo "  [$p unneeded] -> yes" || echo "  [$p unneeded] -> no"
done
echo "  [zypper rm -u htop would also remove stix-fonts] -> $(zypper -n in -q htop >/dev/null 2>&1; zypper -n rm -u -D htop 2>&1 | grep -qw stix-fonts && echo yes || echo no)"

echo "== 1b. zypper rm -u -t pattern (clean-deps) on a fresh pattern"
zypper -n -q in -t pattern fonts_opt >/dev/null 2>&1
echo "  [rm -u -t pattern fonts_opt removes stix-fonts] -> $(zypper -n rm -u -D -t pattern fonts_opt 2>&1 | grep -qw stix-fonts && echo yes || echo no)"
zypper -n -q rm patterns-fonts-fonts_opt >/dev/null 2>&1

echo "== 2. clearing the autoinstalled flag"
A=stix-fonts; B=$(echo "$NEW" | grep -vx "$A" | sed -n 1p); C=$(echo "$NEW" | grep -vx "$A" | sed -n 2p)
zypper -n -q in "$A" >/dev/null 2>&1
echo "  [zypper in (already installed) $A] -> $(isauto "$A"), unneeded: $(unneeded | grep -qx "$A" && echo yes || echo no)"
zypper -n -q in -f "$B" >/dev/null 2>&1
echo "  [zypper in -f (reinstall) $B] -> $(isauto "$B"), unneeded: $(unneeded | grep -qx "$B" && echo yes || echo no)"
sed -i "/^${C}\$/d" "$AI"
echo "  [delete line from AutoInstalled: $C] -> $(isauto "$C"), unneeded: $(unneeded | grep -qx "$C" && echo yes || echo no)"
zypper -n -q in tree >/dev/null 2>&1
echo "  [after another zypper commit: $C] -> $(isauto "$C"), unneeded: $(unneeded | grep -qx "$C" && echo yes || echo no)"
echo "  AutoInstalled header:"; grep '^#' "$AI" | sed 's/^/    /'
