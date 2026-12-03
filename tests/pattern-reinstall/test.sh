#!/bin/bash
echo "== container conf.d:"; for f in /usr/etc/zypp/zypp.conf.d/*; do echo "-- $f"; cat "$f"; done
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf   # behave like a desktop install
zypper -n -q refresh >/dev/null 2>&1; zypper -n -q in gawk >/dev/null 2>&1
PAT=patterns-fonts-fonts_opt; VICTIM=stix-fonts
# only count it if it appears in a "NEW package(s)" block
newpkgs() { "$@" 2>&1 | awk '/NEW package/{f=1;next} /^$/{f=0} f' ; }
check() { if newpkgs "${@:2}" | grep -qw "$VICTIM"; then echo "  [$1] -> REINSTALLS $VICTIM"; else echo "  [$1] -> no"; fi; }
triggers() {
  check "zypper dup"                       zypper -n dup -D
  check "zypper inr"                       zypper -n inr -D
  check "pattern pkg updated"              zypper -n in -f -D $PAT
  check "unrelated install (htop)"         zypper -n in -D htop
  check "zypper verify"                    zypper -n verify -D
}
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in -t pattern fonts_opt >/dev/null 2>&1
echo "== installed after pattern install:"; rpm -q $VICTIM adobe-sourcecodepro-fonts
zypper -n -q rm $VICTIM >/dev/null 2>&1; rpm -q $VICTIM
echo "== DEFAULT (recommends on), pattern installed:"; triggers
echo "== FIX A: solver.onlyRequires = true (drop-in in /etc/zypp/zypp.conf.d):"
printf "[main]\nsolver.onlyRequires = true\n" > /etc/zypp/zypp.conf.d/90-test.conf; triggers; rm /etc/zypp/zypp.conf.d/90-test.conf
echo "== FIX B: package lock (zypper al):"
zypper -n -q al $VICTIM >/dev/null; triggers; zypper -n -q rl $VICTIM >/dev/null
echo "== FIX C: remove pattern (zypper rm -t pattern):"
newpkgs true; zypper -n rm -t pattern fonts_opt 2>&1 | awk '/REMOVED/{f=1} /^$/{f=0} f' | sed 's/^/    /'
rpm -q adobe-sourcecodepro-fonts | sed 's/^/    after pattern removal: /'
triggers
