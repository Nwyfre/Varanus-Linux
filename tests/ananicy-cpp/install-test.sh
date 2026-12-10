#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test ananicy-cpp with ananicy-rules-cachyos in a throwaway Tumbleweed container.
# Run from the repo root after tools/local-build ananicy-cpp and ananicy-rules-cachyos:
#   docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/ananicy-cpp:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# The daemon itself (BPF process listener, renicing) needs a booted system.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
# shellcheck disable=SC2329  # called indirectly via check
not_err() { ! grep -qE '\[(error|critical)\]' <<<"$(ananicy-cpp dump rules 2>&1)"; }
# shellcheck disable=SC2329  # called indirectly via check
rule_has() { grep -q "$2" <<<"$(grep -A6 "^    \"$1\"" /tmp/rules.json)"; }

zypper -n -q ref >/dev/null
zypper -n -q --no-gpg-checks in /rpms/ananicy-cpp/ananicy-cpp-*.x86_64.rpm \
  /rpms/ananicy-rules-cachyos/ananicy-rules-cachyos-*.noarch.rpm >/dev/null \
  || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q ananicy-cpp ananicy-rules-cachyos | tr '\n' ' ')"

check "ananicy-cpp requires a rules set (ananicy-rules)" quiet rpm -q --whatprovides ananicy-rules
check "ananicy.conf in /etc/ananicy.d" test -f /etc/ananicy.d/ananicy.conf
check "rules are marked %config" quiet rpm -q --configfiles ananicy-rules-cachyos
# ananicy-cpp logs to stdout; the rules JSON starts at the first "{" line.
ananicy-cpp dump rules 2>&1 | sed -n '/^{/,$p' > /tmp/rules.json
n=$(grep -c '^    "' /tmp/rules.json)
check "dump rules loads the full set ($n rules)" test "$n" -gt 10000
check "no errors while loading rules" not_err
check "Proton game rule present (ds.exe is a Game)" rule_has ds.exe '"type": "Game"'
check "rpm -V clean" rpm -V ananicy-cpp ananicy-rules-cachyos
exit $fail
