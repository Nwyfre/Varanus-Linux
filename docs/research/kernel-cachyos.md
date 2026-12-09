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
  `scripts/config`. Defaults: `_cpusched=cachyos` (EEVDF: see "Spec findings"; Varanus uses linux-cachyos-bore's `bore`, see "BORE"), `CACHY`, 1000 Hz,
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
| `SECURITY_LOADPIN` | not set | y, `LOADPIN_ENFORCE=y`, but not in its `LSM` list | Tumbleweed's `LSM` list names `loadpin`, so copying it activated enforcing LoadPin; found by the VM boot test (2026-12-06), now off in the overlay |
| `MODVERSIONS` | y (+ `GENDWARFKSYMS`) | not set | ksym() provides and KMPs use symbol CRCs |
| `ZSWAP_DEFAULT_ON` | not set | y | zswap on top of zram compresses twice (zram.md) |
| `MODULE_SIG_SHA*` | SHA256, not `SIG_ALL` | SHA512, `SIG_ALL` | signing must go through pesign-obs-integration |
| `LOCK_DOWN_IN_EFI_SECURE_BOOT`, `IMA_ARCH_POLICY` | y | absent | SUSE/distro patches; without them Secure Boot doesn't force lockdown. Lockdown patches ported (0003-0007), integrity under SB verified (VM boot test); IMA still off |
| `BTRFS_FS`, `EXT4_FS` | m | y | harmless |
| `KERNEL_ZSTD` | not set | y | GRUB2 + shim boot it (VM boot test, 2026-12-06) |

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

## Spec findings (2026-12-05, writing kernel-cachyos.spec)
Checked against the `cachyos-7.3.7-2` tarball, linux-cachyos 04f0581, and Tumbleweed
kernel-default 7.3.7-1.1 / suse-kernel-rpm-scriptlets / rpm-config-SUSE.
- **The default CachyOS kernel is EEVDF, not BORE.** The PKGBUILD only adds
  `sched/0001-bore-cachy.patch` for `_cpusched` = `bore`, `rt-bore` or `hardened`. With
  the default `cachyos`, its `scripts/config -e SCHED_BORE` is a no-op (the option
  doesn't exist in the tarball), and the pkgdesc says "Linux EEVDF". Varanus follows
  linux-cachyos-bore instead (decisions.md "kernel-cachyos scheduler"); see "BORE" below. `NO_HZ_FULL_NODEF`
  (set for `_tickrate=full`) doesn't exist in the tree either. Found because
  `kernel-cachyos/apply-config.sh` checks that every overlay line survives `olddefconfig`.
- `ksym()` Provides: rpm-config-SUSE's `find-provides.ksyms` runs
  `<buildroot>/usr/lib/modules/<uname>/build/scripts/mod/ksym-provides`, a SUSE-only
  tool (`patches.rpmify/Add-ksym-provides-tool.patch`). It reads `__crc_*` symbols from
  `.symtab`, so the shipped `vmlinux.xz` may drop debug info but must keep its symbol
  table. `kernel-uname-r` and builtin `kmod()` Provides come from the same script
  matching `/usr/lib/modules/*/vmlinux.xz`. The `build` link must be relative to resolve
  inside the buildroot.
- Module path: vanilla `MODLIB` is `/lib/modules`.
  `patches.rpmify/usrmerge-Adjust-module-path-in-the-kernel-sources.patch` reads
  `pkg-config --variable=module_directory kmod` (`/usr/share/pkgconfig/kmod.pc` is in
  `kmod`). KMP builds use the same Makefile, so kernel-cachyos-devel needs `kmod` + `pkgconfig`.
  Both rpmify patches apply cleanly to the CachyOS tree. The other five rpmify patches
  are for SUSE's kABI, kconfig and dummy-tools workflow.
- Scriptlets: `--kernelrelease` is passed *without* the flavor
  (`modules_dir=/usr/lib/modules/$kernelrelease-$flavor`). They create the `/boot` links
  themselves, and with a separate `/boot` they `cp` `sysctl.conf` unconditionally, so the
  kernel must ship `/usr/lib/modules/<uname>/sysctl.conf` (Tumbleweed's sets IPC limits,
  `vm.max_map_count`, `vm.dirty_ratio`). The MOK cert path is hardcoded to
  `/etc/uefi/certs/<id>.crt`.
- Weak deps of kernel-default: Recommends `kernel-firmware`; Suggests (plus
  OrderWithRequires) dracut, perl-Bootloader, systemd-boot, udev, update-bootloader. On
  Varanus none of these are pulled in.
- pesign-obs-integration compresses modules only in the repackage step
  (`BRP_PESIGN_COMPRESS_MODULE`), so modules are installed uncompressed
  (`MODULE_COMPRESS_ALL` off).
- Release scheme: SUSE's `source_rel` = Release without the rebuild counter, and each
  rebuild Obsoletes the earlier rebuilds of the same uname (`kernel-spec-macros`).
- The resulting config (base + overlay) differs from the CachyOS base only in: the overlay
  items, GCC-vs-clang symbols (LTO, KCFI, AutoFDO, KMSAN), toolchain versions, and options
  the base config has but the tree doesn't (`MIN_BASE_SLICE_NS`, `SCHED_POC_SELECTOR`,
  `SATA_INIC162X`, `SENSORS_APPLESMC_T2`; CachyOS's own build drops them too). The module
  signing key type falls back to RSA (base: ECDSA), matching the RSA OBS cert.

## BORE (checked 2026-12-07)
- linux-cachyos-bore (linux-cachyos 04f0581, 7.3.7-2) differs from linux-cachyos only by
  `_cpusched=bore`, which adds `sched/0001-bore-cachy.patch` from `cachyos/kernel-patches`
  (`master`, pinned by `b2sums`) and runs `scripts/config -e SCHED_BORE`. Its `config`
  file is identical; the diff of `prepare()` is only the clang AutoFDO/Propeller lines.
- The patch at kernel-patches f3770b16 ("7.3: Rebase BORE", 2026-11-01) has the same
  b2sum as linux-cachyos-bore's `.SRCINFO`. It is BORE 7.0.0 (Masahito Suzuki); the new
  files carry no SPDX tag (kernel COPYING: GPL-2.0-only).
- It adds `SCHED_BORE` (default y) and `MIN_BASE_SLICE_NS`; CachyOS's config already sets
  the latter to 1600000. Runtime switch and tunables: `kernel.sched_bore`,
  `kernel.sched_burst_*`.
- Container dry run of `%prep` (2026-12-07): patches 0001-0008 apply to cachyos-7.3.7-2
  with `--fuzz=0`, `apply-config.sh` keeps `SCHED_BORE=y`, `make kernelrelease` is
  `7.3.7-3-cachyos`, and `kernel/sched/` (incl. `bore.o`), `fork.o`, `exit.o` and
  `kernel/futex/` compile without warnings.
- OBS build `kernel-cachyos-7.3.7.2-4.1` (uname `7.3.7-4-cachyos`, commit 45644ab,
  2026-12-07): `signing-check.sh` 0 fails (6595 modules); `vm-boot-test.sh` 0 fails with
  and without `SECUREBOOT=1`. `kernel.sched_bore = 1`, the kernel log has "BORE CPU
  Scheduler modification 7.0.0 by Masahito Suzuki", lockdown `none` / `integrity`, and
  everything else as in the "VM boot test" rerun.
- With `scx.service` running a sched-ext scheduler (Varanus default, decisions.md
  "sched-ext"), sched-ext schedules normal tasks, so BORE applies only when scx is off.

## Local build and install test (2026-12-05)
Build: `tools/local-build` on a copy of `kernel-cachyos/` with the release tarball + `.asc`
added (local obs-build doesn't fetch `#!RemoteAsset` sources), 24 cores, about 32 min.
Test: `tests/kernel-cachyos/install-test.sh` (run command in its header) on the resulting RPMs.

| Check | Result |
|---|---|
| `%prep` | gpgv "Good signature from Peter Jung"; both patches apply; every overlay line survives; `make kernelrelease` = `7.3.7-0-cachyos` |
| `%install` | `depmod -ae` with System.map: no unknown symbols; 6595 modules |
| `%check` | `hello.ko` builds with M= against the devel tree in the buildroot (`-march=x86-64-v3 -O3`, objtool, gendwarfksyms); vermagic `7.3.7-0-cachyos`; `_printk` CRC present. BTF for external modules is skipped (no vmlinux in devel, same as kernel-default-devel) |
| Provides | `kernel-uname-r = 7.3.7-0-cachyos`, `multiversion(kernel)`, 32522 `ksym(cachyos:…)`, 6849 `kmod(…)` incl. `ntsync.ko`, `zram.ko` |
| rpmlint | 0 errors; warnings only for upstream files in devel (bashism in `scripts/dev-needs.sh`, duplicate files) |
| Install, `--no-recommends` | Pulls dracut (Requires); scriptlets run depmod and create the `/boot` links. No initrd from the scriptlet in a container, and kernel-default gets none there either. `dracut --no-hostonly --kver 7.3.7-0-cachyos` by hand: 49 MB, 949 modules |
| KMP | `%kernel_module_package cachyos` with `BuildRequires: kernel-cachyos-devel` → `hello-kmp-cachyos` (`updates/hello.ko`, 4 `ksym(cachyos:…)` Requires, `Supplements: packageand(kernel-cachyos:hello)`); `rpm -i --test` resolves against the installed kernel; installs; `modinfo -k` finds it |
| Removal | Clean. A first build left an empty `/usr/lib/modules/<uname>` when the kernel was removed before devel (devel owned `build`/`source` inside it but not the directory); devel now owns it too |

Not covered locally (no OBS cert): module and vmlinuz signing, the cert in `/etc/uefi/certs`,
module compression. Not tested at all yet: booting.

## OBS build and signing (2026-12-06)
Project `home:johnny_swingdice:Varanus:Kernel`, repo `x86_64_v3`, commit 60a75fe,
`kernel-cachyos-7.3.7.2-2.1`. Run it yourself: the commands in the header of
`tests/kernel-cachyos/signing-check.sh` (downloads the RPMs, checks them in a container).

| Check | Result |
|---|---|
| Push trigger | Push of 60a75fe → webhook 200 → `:Kernel` re-synced in about 60 s and rebuilt. The push before `:Kernel` existed got a 404, as expected. A later push that only changed docs and tests (8e773b5) did not rebuild it: the sources under `kernel-cachyos/` were unchanged |
| `%prep` | gpgv "Good signature from Peter Jung" on the server-fetched tarball |
| Build time | `kernel-cachyos.spec` about 93 min on the worker, then a separate `pesign-repackage.spec` job |
| Signing | Log: "Using signing certificate …/_projectcert.crt"; RPMs signed RSA/SHA256 with key 017f0948 (the home project key) |
| Modules | 6595, all `.ko.zst`, all signed by `home:johnny_swingdice OBS Project`, `sig_hashalgo` sha256, vermagic `7.3.7-2-cachyos SMP preempt mod_unload modversions` |
| vmlinuz | One Authenticode signature by the project cert; `sbverify --cert` against the shipped cert: OK |
| Cert | `/etc/uefi/certs/75B9F6A1.crt` (DER, SHA1 prefix of the project cert, expires 2029-02-10); package owns `/etc/uefi` and `/etc/uefi/certs` |
| rpmlint | 0 errors; 9 warnings: upstream scripts/duplicates in devel, `non-conffile-in-etc` for the cert (kernel-default ships it the same way) |

Findings:
- The first OBS build failed in `50-check-filelist`: `/etc/uefi` and `/etc/uefi/certs` were
  unowned. kernel-default owns both with `%dir` (`rpm -qlvp`), so the spec now does too.
  Local builds never hit this, since the cert is only added when `_projectcert.crt` exists.
- `kernelrelease` takes OBS's rebuild counter: release `2.1` gives `7.3.7-2-cachyos`, so
  the uname changes on every OBS rebuild, as with kernel-default. It matching the
  CachyOS tag's `-2` here is a coincidence.
- rpm warns `Invalid version (double separator '-'): 7.3.7-2-cachyos` at build time.
  Not a failure. Probably the `kernel-uname-r` Provides (inferred, not checked against
  kernel-default's build log).

## VM boot test (2026-12-06)
First run: `kernel-cachyos-7.3.7.2-2.1` from `:Kernel` (the build above), in the Tumbleweed
Minimal-VM Cloud image (Snapshot20261204, GRUB2 + shim, cloud-init) under QEMU/KVM with
Tumbleweed's OVMF (`qemu-ovmf-x86_64-202608`). Run it yourself (on the host, QEMU only):
`tests/kernel-cachyos/vm-boot-test.sh`, and `SECUREBOOT=1 PORT=2223 tests/kernel-cachyos/vm-boot-test.sh`
(input files: script header). Both runs used `EXTRA_CMDLINE=loadpin.enforce=0` (see LoadPin below).
Rerun on `7.3.7.2-3.1` (LoadPin off, lockdown patches 0003-0007) at the end of this section.

| Check | No Secure Boot | Secure Boot (MS keys) |
|---|---|---|
| Install (`--no-recommends`) | OK; dracut builds a 33 MB initrd, `/boot/vmlinuz` and `/boot/initrd` links move to cachyos, grub.cfg regenerated | same; `%post` queues the OBS cert (`mokutil --list-new`) |
| Default boot after install | cachyos, no bootloader changes needed | cachyos, after enrolling the cert in MokManager |
| Without `loadpin.enforce=0` | emergency mode: `/boot/efi` fails to mount | not run |
| Cert not enrolled | n/a | shim: "Verification failed: Security Policy Violation", GRUB returns to its menu |
| `systemctl is-system-running` | running | running |
| Taint | 0 (modules verify against the compiled-in OBS cert) | 0 |
| SELinux | Enforcing | Enforcing |
| `/sys/kernel/security/lockdown` | none | **none** (kernel-default: integrity) |
| `modprobe ntsync`, `/boot/efi` (vfat) | OK | OK |
| Kernel log, err and above | only "TDX not supported" (VM) | same |

Findings:
- **LoadPin.** The overlay copied Tumbleweed's `CONFIG_LSM`, which lists `loadpin`.
  Tumbleweed doesn't build LoadPin, but CachyOS does, with `LOADPIN_ENFORCE=y` (and leaves
  it out of its own `LSM` list). The result was enforcing LoadPin: it pins module loading
  to the initrd's filesystem and denies every module from the root fs after switch_root
  (`LoadPin: kernel-module-compressed denied`). `vfat` was among them, so `/boot/efi`
  failed and boot ended in emergency mode. Fixed in `config.varanus`
  (`# CONFIG_SECURITY_LOADPIN is not set`, as Tumbleweed); needs an OBS rebuild and a
  rerun of both tests without `EXTRA_CMDLINE`.
- **No lockdown under Secure Boot.** As expected without SUSE's
  `LOCK_DOWN_IN_EFI_SECURE_BOOT` patch. kernel-default reports `integrity` in the same VM.
- **MOK enrollment needs `mokutil` and a root password.** `cert-script` skips enrollment
  silently when `mokutil` is missing (its UEFI check is `mokutil --sb-state`). The cloud
  image lacks it. Stock Tumbleweed gets it from `patterns-base-bootloader`, which
  Requires `mokutil`, `shim` and `grub2-x86_64-efi` (`tools/tw-pkg info`, 2026-12-06), so
  Recommends being off doesn't drop it. With root locked (`!*` in shadow, as in the
  cloud image), `mokutil --import --root-pw` fails ("Failed to get root password hash"),
  `%post` exits 255, rpm warns, and the kernel stays installed but can't boot under
  Secure Boot. With a root password set, MokManager asks for that password. Handled by
  `varanus-secureboot` (docs/research/secureboot.md).
- `KERNEL_ZSTD`: GRUB2 and shim boot the zstd-compressed bzImage without issue.
- MokManager (shim 16.1) key sequence, automated in the test: any key, Enroll MOK,
  Continue, Yes, password, Reboot.

Rerun (2026-12-06): `kernel-cachyos-7.3.7.2-3.1` (uname `7.3.7-3-cachyos`), built on
`:Kernel` from commit 0f1bd54, same image and commands, **without** `EXTRA_CMDLINE`.
`signing-check.sh` on the RPM: 0 fails (6595 modules, all signed and `.ko.zst`).

| Check | No Secure Boot | Secure Boot (MS keys) |
|---|---|---|
| Boot without `loadpin.enforce=0` | OK, `system running` | OK, `system running` |
| `/sys/kernel/security/lsm` | `lockdown,capability,landlock,yama,safesetid,selinux,bpf` | same |
| `/sys/kernel/security/lockdown` | none | **integrity** (as kernel-default) |
| Taint, SELinux, `/boot/efi`, `modprobe ntsync` | 0, Enforcing, OK, OK | same |
| Kernel log, err and above | only "TDX not supported" (VM) | same |
| Test result | 0 fails | 0 fails |

LoadPin is gone from the LSM list, and lockdown loads first (`SECURITY_LOCKDOWN_LSM_EARLY`).

Rerun (2026-12-09): `kernel-cachyos-7.3.7.2-6.2` (uname `7.3.7-6-cachyos`), the first build
with `Requires(pre): varanus-cpu-check` and the RPM arch exception (decisions.md "CPU
check": built as `x86_64`, still `-march=x86-64-v3`). Same image and commands; both tests
now add the `:Core` `x86_64_v3` repository for `varanus-cpu-check`.

| Test | Result |
|---|---|
| `signing-check.sh` | 0 fails: 6595 modules signed and `.ko.zst`, vmlinuz verifies against the shipped cert |
| `install-test.sh` (container, `--no-recommends`) | 0 fails: install, dracut, KMP built against `kernel-cachyos-devel`, ksym() Requires resolve, clean removal |
| `vm-boot-test.sh`, no Secure Boot | 0 fails: boots by default, running, untainted, lockdown none, BORE, SELinux enforcing |
| `vm-boot-test.sh`, Secure Boot (MS keys) | 0 fails: cert queued and enrolled through MokManager, boots by default, lockdown integrity, untainted |

## Still to verify
- Booting on hardware, with and without Secure Boot.
- sdboot and grub2-bls images (Tumbleweed offers both; tested only classic GRUB2).
- What integrity lockdown blocks in practice on a gaming system (e.g. MSR writes for
  undervolting tools, hibernation) under Secure Boot. Expected to match kernel-default,
  not tested. The lockdown patches themselves (0003-0007, from Factory kernel-source 7.3.7
  `patches.suse`; arm64 patches left out) are verified in the VM rerun above.
- SUSE also carries `KEYS-Make-use-of-platform-keyring-for-module-signatu.patch` (module
  signatures checked against the platform keyring). Not ported: our modules and KMPs are
  signed with the built-in OBS cert. Whether a user's own MOK-signed module (DKMS) loads
  under lockdown without it is unverified.
- `IMA` is off in CachyOS's config (Tumbleweed: on).
- Whether a clang-built kernel complicates KMPs (they must build with `LLVM=1`).

## Bump automation (2026-12-09)
Run: `tools/kernel-bump [--check]`, then
`docker run --rm -v "$PWD/kernel-cachyos:/pkg:ro" -v "$PWD/tests/kernel-cachyos:/t:ro" opensuse/tumbleweed bash /t/prep-check.sh`

| Case | Result |
|---|---|
| `prep-check.sh` on cachyos-7.3.7-2 (baseline) | PASS: digests and signature OK, `7.3.7-0-cachyos`, 8 patches reverse cleanly (about 1.5 min) |
| Same, with one context line of 0008 changed (negative control) | FAIL in `rpmbuild -bp` |
| `tools/kernel-bump` with upstream at linux-cachyos a69c6f05 | `cachyos-7.3.7-2` → `cachyos-7.3.8-1`, same series, nothing to review |
| `prep-check.sh` on the result | PASS (`7.3.8-0-cachyos`) |
| `tools/kernel-bump` again | `changed=0`, no file changes |

- 7.3.8-1 keeps the config (b2sum `e6fc382d…`, the same as 7.3.7-2's) and the BORE patch
  (kernel-patches f3770b16, b2sum `355a279d…`).
- `linux-cachyos/config` and `linux-cachyos-bore/config` were identical at 04f0581.
  `config.cachyos` now names the `-bore` path.
- Our patch files are a 3-line header, a blank line, then the upstream patch unchanged.
  `config.cachyos` is a 3-line header followed by the upstream config.
- The `PKGBUILD` diff from 7.3.7-2 to 7.3.8-1 touches only `_minor`, `_tagrel`, `pkgrel`
  and `b2sums`, so the version filter in `tools/kernel-bump` covers those lines.
- `rpmspec -P` drops `#!RemoteAsset` comments, so `prep-check.sh` pairs the digests
  with Source tags in the raw spec. `%autosetup` applies patches without output, so the
  check proves them by reversing them in reverse order (later lockdown patches touch
  lines of earlier ones).
