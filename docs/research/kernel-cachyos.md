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

## KMP macros with a standalone flavor (tested 2026-12-05)
Run: `docker run --rm -v "$PWD/tests/kernel-cachyos:/t:ro" opensuse/tumbleweed bash /t/kmp-flavor.sh`

Setup: kernel-default-devel + kernel-macros 7.3.7-1.1. The test clones the `default`
obj tree as a fake `cachyos` flavor (kernelrelease `7.3.7-1-cachyos`) and builds a
one-file KMP with `%kernel_module_package` (no flavor arguments).

| Case | KMPs built | Module file | vermagic | Deps |
|---|---|---|---|---|
| A: `default` + `cachyos` trees | `hello-kmp-cachyos`, `hello-kmp-default` | `/usr/lib/modules/7.3.7-1-<flavor>/updates/hello.ko` | `7.3.7-1-<flavor>` | `ksym(<flavor>:…)`, `Enhances: kernel-<flavor>`, `Supplements: packageand(kernel-<flavor>:hello)` |
| B: only `cachyos` | `hello-kmp-cachyos` | `/usr/lib/modules/7.3.7-1-cachyos/updates/hello.ko` | `7.3.7-1-cachyos` | same, `cachyos` |

How the macros find a flavor (read from `macros.kernel-source` and
`kernel-module-subpackage` in kernel-macros, and `find-requires.ksyms` in rpm-config-SUSE):
- Flavors are the entries of `/usr/src/linux-obj/%_target_cpu/`. For each one the macro
  runs `make -C <dir> kernelrelease` and takes `kver` = the release minus its last
  `-` field. The module dir is `/usr/lib/modules/<kver>-<flavor>`, so the directory
  name must equal the release suffix (`cachyos` ↔ `7.3.7-2-cachyos`).
- `make kernelrelease` doesn't read `include/config/kernel.release`. `scripts/setlocalversion`
  recomputes it from `CONFIG_LOCALVERSION` in `include/config/auto.conf` plus any
  `localversion*` files in the obj and source trees. SUSE puts the whole suffix in
  `CONFIG_LOCALVERSION` (`"-1-default"`) and ships no localversion files.
- KMP Requires are `ksym(<flavor>:<symbol>) = <crc>`, taken from `modprobe
  --dump-modversions`. Without `MODVERSIONS` there are no CRCs, so a KMP isn't tied to the kernel ABI.
- `find-requires.ksyms` skips packages named `kernel-*`, so the kernel itself gets no ksym Requires.

What this means for the kernel-cachyos spec:
- kernel-cachyos-devel must ship `/usr/src/linux-<krel-base>-obj/x86_64/cachyos` (Makefile
  with `KBUILD_OUTPUT`, `.config`, `include/config/auto.conf`, `Module.symvers`, generated
  headers, scripts) plus a `%ghost` `/usr/src/linux-obj/x86_64/cachyos` symlink set in
  `%post`, as kernel-default-devel does.
- Put the release suffix in `CONFIG_LOCALVERSION` (`-<pkgrel>-cachyos`), not in the
  CachyOS `localversion.10`/`.20` files. Otherwise the devel package has to ship those
  files too, or the KMP macro computes the wrong kver.
- The package must be named `kernel-cachyos` (the KMP `Enhances`/`Supplements` use
  `kernel-<flavor>`), and it must provide `ksym(cachyos:…)` with CRCs that match `Module.symvers`.
  Not tested: SUSE's provides generator on a non-SUSE kernel (Vertigo.Red uses it).
- KMP specs should `BuildRequires: kernel-cachyos-devel`, not
  `%kernel_module_package_buildreqs` (that pulls `kernel-syms`, i.e. SUSE's flavors), and
  can name the flavor (`%kernel_module_package cachyos`). The macros need no change.

## Module signing: how SUSE does it (read 2026-12-05, OBS-verified 2026-12-05)
Sources: pesign-obs-integration 10.2+git20261118 (`README.md`, `brp-99-pesign`),
`openSUSE:Factory/kernel-source/kernel-default.spec`, suse-kernel-rpm-scriptlets
(`cert-pre`, `cert-posttrans`).
- `# needssslcertforbuild` in the spec makes OBS put the project's X.509 cert in
  `%_sourcedir/_projectcert.crt`. `brp-99-pesign` (end of `%install`) hashes the files
  in `$BRP_PESIGN_FILES` into `OTHER/<name>.cpio.rsasign`. The OBS signer signs the
  hashes, and a generated `pesign-repackage.spec` rebuilds the RPMs with signatures appended (`.ko`)
  or embedded (EFI images).
- kernel-default: the `.crt` files in `%_sourcedir` become `CONFIG_MODULE_SIG_KEY`
  (cert only, no private key), so the project cert lands in the kernel's built-in
  trusted keyring. `BRP_PESIGN_FILES="%modules_dir/%image *.ko"`. Modules are signed
  by OBS, not by `make` (TW has `MODULE_SIG_ALL` unset). The cert is also shipped as
  `/etc/uefi/certs/<sha1-8>.crt`, and every scriptlet gets `--certs <id>`.
- So modules and KMPs signed by the same project key load without MOK. MOK is
  only needed so shim boots the kernel: `cert-posttrans` runs `mokutil --import <crt>
  --root-pw` (with `--ca-check`) when the system is UEFI and mokutil exists.
- Overlay consequence: keep `MODULE_SIG_ALL` unset (CachyOS sets it; with a cert-only
  key `make modules_install` can't sign).
- Our project: `home:johnny_swingdice` has a GPG key (RSA 4096, id 92f2ed99017f0948)
  and its subprojects inherit it. Before the probe, `_keyinfo?withsslcert=1` returned no
  SSL cert. After the first `needssslcertforbuild` build (in `:Probe`) it returns one:
  serial `0x79f7b4a6cda31344ca0633ac67e12db37a035a33`, RSA 4096,
  `CN=home:johnny_swingdice OBS Project`, valid 2026-12-03 to 2029-02-10 (same window as
  the GPG key). So OBS creates the cert on demand, and `:Kernel` will inherit it.
- OBS run (see "OBS probe results" below): the signed `hello.ko` carries the project cert.
- Open: mokutil is not required by the scriptlets (onlyRequires: who pulls it in?), and
  what `--root-pw` does when root is locked.

## Server-side tarball fetch: `#!RemoteAsset` (local + OBS run 2026-12-05)
- obs-scm-bridge 0.8.1 runs `/usr/lib/build/download_assets` when it runs as the OBS
  service daemon (`OBS_SERVICE_DAEMON`). obs-build's spec parser (`Build/Rpm.pm`) reads a
  `#!RemoteAsset: sha256:<hex>` line and binds it to the next `Source:` URL (macros expanded).
- GitHub's release API lists a `sha256:` digest per asset, so the bump Action can
  fill the line in without downloading: `cachyos-7.3.7-2.tar.gz` 270052763 bytes,
  `sha256:48ac022acf159c0c0d6ef9a79868e6fefde20eaa78b02efd372d64607c6f8d86`.
- Local run (`download_assets --noassetdir` + `tools/local-build` on a copy of
  `tests/obs-probe/pkg/` in `build-out/`): both assets fetched and digest-checked;
  `gpgv` with `pkg/cachyos.keyring` → "Good signature from Peter Jung" (key
  E8B9AA39…54FE, signed 2026-12-01).
- OBS run: works; see "OBS probe results" below.

## OBS probe results (2026-12-05)
Repro: `tests/obs-probe/README.md` (throwaway `home:johnny_swingdice:Varanus:Probe`,
repo `tumbleweed` = openSUSE:Factory/snapshot, package synced by scmsync from main at d26f927).
The project was deleted after the run.

| Check | Result |
|---|---|
| scmsync fetches `#!RemoteAsset` sources server-side | Yes. `osc ls -l` lists `cachyos-7.3.7-2.tar.gz` (270052763 bytes) and `.asc` in r1, within about 1 min of the package meta |
| `gpgv` with `cachyos.keyring` in `%prep` | `Good signature from "Peter Jung <admin@ptr1337.dev>"` (key E8B9AA39…54FE) |
| `_projectcert.crt` present with `# needssslcertforbuild` | Yes: `subject=CN=home:johnny_swingdice OBS Project` (first build; no cert existed before) |
| `brp-99-pesign` | `Using signing certificate …/_projectcert.crt`, `Creating …/OTHER/varanus-obs-probe.cpio.rsasign` |
| Repackage pass | OBS ran a second job, `build pesign-repackage.spec`, on another worker. Status went building → scheduled → building → finished → succeeded, about 7 min in total |
| Signed module (`modinfo -F` on `hello.ko` from `osc getbinaries`) | signer `home:johnny_swingdice OBS Project`, sig_key `79:F7:B4:…:5A:33` (= cert serial), sig_hashalgo `sha256`; trailer `~Module signature appended~` |

Notes: the tools container has no `modinfo` (kmod); the host's was used on the extracted file.
`BRP_PESIGN_FILES` exported in `%install` was enough. No prjconf change was needed.

## Still to verify
- Whether a clang-built kernel complicates KMPs (they must build with `LLVM=1`).
