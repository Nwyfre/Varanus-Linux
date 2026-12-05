#!/bin/bash
# SPDX-License-Identifier: MIT
# Compare integration-relevant options of Tumbleweed's kernel-default config with the
# CachyOS base config (linux-cachyos/config, before its PKGBUILD's scripts/config edits).
# Runs on the host: git + curl, plus tools/tw for the RPM.
#   tests/kernel-cachyos/config-compare.sh [linux-cachyos-ref]   (default: master)
# Results: docs/research/kernel-cachyos.md
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(git -C "$here" rev-parse --show-toplevel)
ref=${1:-master}
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
# shellcheck disable=SC2016  # expanded inside the container
"$repo/tools/tw" bash -c '
  set -euo pipefail
  zypper -n -q --gpg-auto-import-keys ref >/dev/null
  zypper -n -q --pkg-cache-dir /tmp/c download kernel-default >/dev/null
  r=$(find /tmp/c -name "kernel-default-[0-9]*.rpm"); rpm -qp "$r" >&2
  rpm2cpio "$r" | cpio -i --quiet --to-stdout "./usr/lib/modules/*/config"' > "$w/tw.config"
git clone -q --depth 1 --branch "$ref" https://github.com/CachyOS/linux-cachyos.git "$w/lc"
echo "linux-cachyos $(git -C "$w/lc" log -1 --format='%h %cs') $(grep -E '^_major=|^_minor=' "$w/lc/linux-cachyos/PKGBUILD" | tr '\n' ' ')" >&2
keys="LSM DEFAULT_SECURITY_SELINUX DEFAULT_SECURITY_APPARMOR SECURITY_SELINUX SECURITY_APPARMOR
LOCK_DOWN_IN_EFI_SECURE_BOOT IMA_ARCH_POLICY MODULE_SIG MODULE_SIG_ALL MODULE_SIG_SHA256
MODULE_SIG_SHA512 MODULE_SIG_KEY INTEGRITY_PLATFORM_KEYRING INTEGRITY_MACHINE_KEYRING
MODULE_COMPRESS_ZSTD MODVERSIONS GENDWARFKSYMS BTRFS_FS EXT4_FS DEBUG_INFO_BTF
SCHED_CLASS_EXT SCHED_BORE CACHY HZ PREEMPT_DYNAMIC NO_HZ_FULL TRANSPARENT_HUGEPAGE_ALWAYS
GENERIC_CPU X86_64_VERSION LTO_CLANG_THIN NTSYNC ZRAM ZSWAP_DEFAULT_ON RUST KERNEL_ZSTD SUSE_KERNEL"
printf '%-30s | %-50s | %s\n' option tumbleweed cachyos
for k in $keys; do
  a=$(grep -E "^(# )?CONFIG_${k}[= ]" "$w/tw.config" | head -1 || true)
  b=$(grep -E "^(# )?CONFIG_${k}[= ]" "$w/lc/linux-cachyos/config" | head -1 || true)
  printf '%-30s | %-50s | %s\n' "$k" "${a#CONFIG_"$k"}" "${b#CONFIG_"$k"}"
done
