#!/bin/bash
# SPDX-License-Identifier: MIT
# Check the signing of a kernel-cachyos RPM built on OBS: every module signed by the
# OBS project cert and zstd-compressed, vmlinuz Authenticode-signed and verifiable
# against the cert the package ships in /etc/uefi/certs. Extracts the RPM, installs nothing.
# Runs in a throwaway Tumbleweed container, with the RPMs from OBS:
#   tools/tw osc getbinaries -d build-out/obs-kernel \
#     home:johnny_swingdice:Varanus:Kernel kernel-cachyos x86_64_v3 x86_64
#   docker run --rm -v "$PWD/build-out/obs-kernel:/rpms:ro" \
#     -v "$PWD/tests/kernel-cachyos:/t:ro" opensuse/tumbleweed bash /t/signing-check.sh
# Results: docs/research/kernel-cachyos.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0
zypper -n -q in sbsigntools kmod zstd openssl cpio >/dev/null

rpm=$(ls /rpms/kernel-cachyos-[0-9]*.x86_64.rpm)
x=$(mktemp -d)
(cd "$x" && rpm2cpio "$rpm" | cpio -idm --quiet)
moddir=$(ls -d "$x"/usr/lib/modules/*-cachyos)
echo "== $(basename "$rpm"), $(basename "$moddir")"

certs=("$x"/etc/uefi/certs/*.crt)
[ "${#certs[@]}" = 1 ] && [ -f "${certs[0]}" ] && ok "cert ${certs[0]#"$x"}" || bad "no single cert in /etc/uefi/certs"
openssl x509 -inform DER -in "${certs[0]}" -noout -subject -enddate
openssl x509 -inform DER -in "${certs[0]}" -out "$x/cert.pem"
cn=$(openssl x509 -in "$x/cert.pem" -noout -subject -nameopt multiline | sed -n 's/^ *commonName *= *//p')

files=$(rpm -qpl "$rpm" 2>/dev/null)   # not piped into grep -q: SIGPIPE + pipefail
grep -qx /etc/uefi/certs <<<"$files" && ok "package owns /etc/uefi/certs" || bad "/etc/uefi/certs unowned"

total=0 unsigned=0 wrong=0
while IFS= read -r m; do
  total=$((total + 1))
  s=$(modinfo -F signer "$m")
  [ -z "$s" ] && unsigned=$((unsigned + 1)) || { [ "$s" = "$cn" ] || wrong=$((wrong + 1)); }
done < <(find "$moddir" -name '*.ko*')
plain=$(find "$moddir" -name '*.ko' | wc -l)
echo "  modules: $total, unsigned: $unsigned, other signer: $wrong, uncompressed: $plain"
[ "$total" -gt 0 ] && [ "$unsigned" = 0 ] && [ "$wrong" = 0 ] && ok "all modules signed by '$cn'" || bad "module signing"
[ "$plain" = 0 ] && ok "all modules .ko.zst" || bad "uncompressed modules"
grep -qx sha256 <<<"$(modinfo -F sig_hashalgo "$(find "$moddir" -name 'ntsync.ko*')")" && ok "sig_hashalgo sha256" || bad "sig_hashalgo"

sbverify --cert "$x/cert.pem" "$moddir/vmlinuz" >/dev/null 2>&1 && ok "vmlinuz signature verifies against the shipped cert" || bad "vmlinuz signature"

echo "fails: $fails"
exit "$fails"
