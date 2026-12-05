# kernel-cachyos: upstream layout and Tumbleweed integration (checked 2026-12-05)

Run it yourself: `tests/kernel-cachyos/config-compare.sh [linux-cachyos-ref]` (config
table). The other facts come from the commands quoted inline.

Setup: Tumbleweed kernel-default 7.3.7-1.1; linux-cachyos at 04f0581 (2026-12-04),
`_major=7.3 _minor=7`, release tag `cachyos-7.3.7-2`.

## How CachyOS ships its kernel now
- The patchset only ships as a pre-patched tree: GitHub release
  `CachyOS/linux` tag `cachyos-7.3.7-2`, assets `cachyos-7.3.7-2.tar.gz` (270 MB) and
  `.tar.gz.asc` (published 2026-12-01). The PKGBUILD's `source=` uses exactly these and
  checks the signature against Peter Jung (E8B9AA39F054E30E8290D492C3C4820857F654FE) and
  Eric Naim (E18447AC260021D31F3FF6C4C8A2A4774B8B63C4).
- `CachyOS/kernel-patches/7.3` holds only `misc/` and `sched/` (optional extras), no
  base patch. So "kernel.org sources + CachyOS patchset" is no longer how upstream
  distributes it.
- `linux-cachyos/config` is a base config; `prepare()` then edits it with
  `scripts/config`. Defaults: `_cpusched=cachyos` (`SCHED_BORE`), `CACHY`, 1000 Hz,
  full tickless, full preempt, `-O3`, THP always, clang ThinLTO (`_use_llvm_lto=thin`;
  with `none` the package is named `linux-cachyos-gcc`), and `-march=native` unless
  `_processor_opt` is set (`GENERIC_V3` sets `X86_64_VERSION=3`).
- Release string: `localversion.10-pkgrel` + `localversion.20-pkgname`, so
  `7.3.7-2-cachyos`.

## How kernel-default hooks into Tumbleweed
From `rpm -qp --provides/--requires/--scripts` on kernel-default-7.3.7-1.1:
- Every scriptlet (`pre`, `post`, `preun`, `postun`, `posttrans`) calls
  `/usr/lib/module-init-tools/kernel-scriptlets/rpm-<phase> --name --version --release
  --kernelrelease --image vmlinuz --flavor default --usrmerged 1 --certs <id>`, from
  `suse-kernel-rpm-scriptlets`. These handle depmod, the initrd and the bootloader.
- Requires: `suse-kernel-rpm-scriptlets`, `suse-module-tools`, `kmod-zstd`,
  `distribution-release`, `coreutils`, `awk`, `modutils`.
- Provides: `multiversion(kernel)` (zypp keeps several kernels), `kernel-uname-r =
  7.3.7-1-default`, `kernel-default = …`, 31333 `ksym(...)` and 5680 `kmod(...)`.
  varanus-settings and zram-generator rely on `kmod(ntsync.ko)` / `kmod(zram.ko)`.

## Config differences that need a Varanus overlay
From the config-compare table (CachyOS base config vs kernel-default):

| Option | Tumbleweed | CachyOS base | Why it matters |
|---|---|---|---|
| `LSM` | includes `apparmor,selinux` | `landlock,lockdown,yama,integrity,bpf` | Varanus keeps SELinux enforcing |
| `MODVERSIONS` | y (+ `GENDWARFKSYMS`) | not set | ksym() provides and KMPs use symbol CRCs |
| `ZSWAP_DEFAULT_ON` | not set | y | zswap on top of zram compresses twice (zram.md) |
| `MODULE_SIG_SHA*` | SHA256, not `SIG_ALL` | SHA512, `SIG_ALL` | signing must go through pesign-obs-integration |
| `LOCK_DOWN_IN_EFI_SECURE_BOOT`, `IMA_ARCH_POLICY` | y | absent | SUSE/distro patches; without them Secure Boot doesn't force lockdown |
| `BTRFS_FS`, `EXT4_FS` | m | y | harmless |
| `KERNEL_ZSTD` | not set | y | check that the scriptlets/bootloader accept it (unverified) |

SELinux, AppArmor, module compression (zstd), BTF, sched_ext, ntsync and zram already match.

## Prior art on OBS (read, not copied)
- `home:Vertigo.Red:kernels/kernel-cachyos`: built for Tumbleweed (7.3.0, x86-64-v3, GCC,
  no LTO); succeeded on 2026-12-05. It uses the `rpm-*` scriptlets, `multiversion(kernel)`,
  SUSE's ksym-provides tool, and devel under `/usr/src/linux-<krel>`. It has no
  pesign/MOK and no SUSE KMP layout. Its README lists the rpmlint problems
  (empty Kbuild files in devel).
- `home:Aisen:linux-cachyos`: failed, last changed in February.
- `home:Pihaar:cachyos-rhel`: RHEL, not relevant.

## Still to verify
- SUSE's KMP macros (`%kernel_module_package`) expect the kernel-source devel layout
  (`/usr/src/linux-<ver>-obj/<arch>/<flavor>`). Does a standalone flavor work with it?
- How pesign-obs-integration signs vmlinuz and modules in a home project, and which
  keyring trusts the project cert after MOK enrollment.
- Server-side fetching of a 270 MB tarball plus `.asc` on build.opensuse.org
  (`download_files` service or source URL + keyring); `obs_scm` would clone the whole
  kernel history.
- Whether a clang-built kernel complicates KMPs (they must build with `LLVM=1`).
