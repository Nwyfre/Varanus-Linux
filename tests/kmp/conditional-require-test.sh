#!/bin/bash
# SPDX-License-Identifier: MIT
# Does a noarch meta with `Requires: (<name>-kmp-cachyos if kernel-cachyos)` (planned for
# varanus-gaming) pull the KMPs only where kernel-cachyos is installed, in either order,
# with Recommends off? Builds a throwaway meta, then installs meta and kernel both ways.
# Runs in a throwaway Tumbleweed container, with the OBS RPMs (tools/tw osc getbinaries):
#   docker run --rm -v "$PWD/build-out/obs-kernel-7.3.8:/kernel:ro" \
#     -v "$PWD/build-out/obs-kmp:/kmp:ro" -v "$PWD/tests/kmp:/t:ro" \
#     opensuse/tumbleweed bash /t/conditional-require-test.sh
# Results: docs/research/kmp.md
set -uo pipefail
z() { zypper -n --no-gpg-checks "$@"; }
state() {   # which of the watched packages are installed
  local p s=""
  for p in kernel-cachyos xpadneo-kmp-cachyos xone-kmp-cachyos xpadneo xone kernel-default; do
    rpm -q "$p" >/dev/null 2>&1 && s+="$p "
  done
  echo "${s:-none}"
}

# kernel-cachyos has Requires(pre): varanus-cpu-check, which comes from :Core.
z -q ar -f -t plaindir dir:/kernel kernel
z -q ar -f -t plaindir dir:/kmp kmp
z -q ar -f https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/ core
z -q --gpg-auto-import-keys ref >/dev/null
z -q in --no-recommends rpm-build >/dev/null || { echo "rpm-build install failed"; exit 1; }

mkdir -p /tmp/meta && cat >/tmp/meta/meta.spec <<'EOF'
Name:           varanus-test-meta
Version:        1
Release:        0
Summary:        Test meta
License:        MIT
BuildArch:      noarch
Requires:       (xpadneo-kmp-cachyos if kernel-cachyos)
Requires:       (xone-kmp-cachyos if kernel-cachyos)
%description
Test.
%files
EOF
rpmbuild -bb --define "_rpmdir /tmp/meta" /tmp/meta/meta.spec >/dev/null 2>&1 || { echo "rpmbuild failed"; exit 1; }
meta=$(ls /tmp/meta/noarch/varanus-test-meta-*.rpm)

echo "[baseline] -> installed: $(state)"
z in --no-recommends "$meta" >/tmp/a.log 2>&1 || { tail -20 /tmp/a.log; exit 1; }
echo "[meta alone] -> installed: $(state)"
z in --no-recommends kernel-cachyos >/tmp/b.log 2>&1 || { tail -20 /tmp/b.log; exit 1; }
echo "[then kernel-cachyos] -> installed: $(state)"
z rm -D xpadneo-kmp-cachyos >/tmp/c.log 2>&1
echo "[dry-run remove xpadneo-kmp-cachyos] -> would remove: $(sed -n '/to be REMOVED/,/^$/p' /tmp/c.log | tail -n +2 | xargs)"

z rm --clean-deps varanus-test-meta kernel-cachyos >/dev/null 2>&1
echo "[cleanup] -> installed: $(state)"
z in --no-recommends kernel-cachyos >/tmp/d.log 2>&1 || { tail -20 /tmp/d.log; exit 1; }
echo "[kernel-cachyos alone] -> installed: $(state)"
z in --no-recommends "$meta" >/tmp/e.log 2>&1 || { tail -20 /tmp/e.log; exit 1; }
echo "[then meta] -> installed: $(state)"
