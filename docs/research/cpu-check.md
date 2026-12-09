# Refusing CPUs below x86-64-v3 in packages (tested 2026-12-08)

Decision: decisions.md "CPU target: x86-64-v3 first; v4 and znver4 later" (the add-on repo
must refuse non-v3 CPUs). This note covers how a package can refuse, and the gate chosen
(decisions.md "CPU check").

Run it yourself (throwaway container, on an x86-64-v3 host without AVX-512):
`docker run --rm -v "$PWD/tests/cpu-check:/t:ro" opensuse/tumbleweed bash /t/test.sh`

## Setup
- Tumbleweed container: rpm 4.20.1, libzypp 17.38.17, zypper 1.14.102.
- Test packages built in the container with `rpmbuild --target`, in a local repo
  (`createrepo_c`, priority 1). The host CPU is x86-64-v3, so a package with arch
  `x86_64_v4` stands in for an `x86_64_v3` package on an older CPU.

## Results
| Case | Result |
|---|---|
| A1: package `refuse` with a failing Lua `%pretrans` (`error(...)`) | rc 8, "lua script failed: refused: ...", `refuse` not installed (both modes) |
| A2: `needs-refuse` (Requires: refuse) + unrelated `plain`, single rpm transaction (`ZYPP_SINGLE_RPMTRANS=1`) | rc 8; `refuse` skipped, **`needs-refuse` and `plain` installed** |
| A2, classic mode (Tumbleweed's default) | rc 8; `refuse` skipped, `needs-refuse` not installed (zypper `-n` aborts after the error), `plain` installed (committed before it) |
| A3: `rpm -i refuse plain` | rc 2; `refuse` skipped, `plain` installed |
| B0: arch `x86_64_v3` package via zypper | installed |
| B1: arch `x86_64_v4` package via zypper | rc 104, "'v4pkg' not found in package names": the solver doesn't offer it |
| B2: arch `x86_64_v4` package via `rpm -i` | rc 1, "intended for a different architecture" |
| C1: `Requires: namespace:modalias(cpu:...)` with the v3 feature list, via zypper | rc 4, "nothing provides ..." **on a v3 CPU** |
| C2: the same with the v4 (AVX-512) list | rc 4, "nothing provides ..." |
| C3: C1's package via `rpm -i` | rc 1, failed dependencies |

Facts read along the way:
- rpm knows `x86_64_v2/v3/v4` (`rpm --showrc`): "install arch: x86_64_v3" here, compatible
  archs `x86_64_v3 x86_64_v2 x86_64 ... noarch`, so rpm detects the level from the CPU.
- libzypp detects it too: zypper.log "CPU has 'x86_64': architecture upgraded to 'x86_64_v3'",
  "SystemArchitecture: 'x86_64_v3'".
- Tumbleweed's default commit mode is classic: `/usr/libexec/zypp/zypp-rpm` (the single
  transaction backend) shows up in zypper.log only with `ZYPP_SINGLE_RPMTRANS=1`.
- Tumbleweed's own v3 pattern (`patterns-glibc-hwcaps-x86_64_v3`) has no hard gate: it
  `Supplements: (glibc and namespace:modalias(cpu:type%3Ax86*%3Afeature%3A*0080*...*))`,
  so zypper only adds it on matching CPUs.

## Conclusions
- A failing `%pretrans` is a soft gate. It refuses its own package with a readable message
  and a non-zero zypper exit, but other packages in the transaction can still be installed,
  including ones that require it (single transaction mode). In the default classic mode a
  gate package that the v3 packages require is committed before them, so zypper stops there.
- Package arch `x86_64_v3` is a hard gate built into rpm and libzypp: on an older CPU the
  packages aren't installable at all, so the solver refuses before anything is installed.
  Unverified: whether OBS can build and publish RPMs with that arch (a `x86_64_v3` OBS
  repository builds `x86_64` RPMs today), and how i586 and noarch packages fit.
- `namespace:modalias` works only in `Supplements` (as Tumbleweed uses it); as a `Requires`
  it is never satisfied, even on a matching CPU.
- Inferred, not tested: a `%pretrans` gate can't run in an OBS or KIWI build root on a
  worker CPU below v3 without a build-environment skip (`/.buildenv`, as SUSE's kernel
  scriptlets check).

## The gate in a VM (2026-12-08)
Run: `tests/cpu-check/vm-test.sh` (host, QEMU; Minimal-VM Cloud image, `-cpu IvyBridge`, then
`-cpu host`). `varanus-cpu-check` 0.1.0. 7 checks, 0 failures.

| CPU model | Loader (`ld-linux-x86-64.so.2 --help`) | `zypper in varanus-cpu-check` |
|---|---|---|
| IvyBridge | v4; v3; v2 (supported, searched) | rc 8, "lua script failed: this CPU doesn't support x86-64-v3 ...", not installed; with `VARANUS_SKIP_CPU_CHECK=1`: installed |
| host (v3) | v4; v3 (supported, searched); v2 (supported, searched) | installed, rc 0 |

- zypper runs rpm with `GLIBC_TUNABLES=glibc.cpu.hwcaps=-SSE4_1,-arch_3_00,-z13` (written
  to a file from `%pretrans` by a debug build; `rpm -i` and `rpm --eval` don't have it).
  The loader then reports no level as supported, so the first version of the gate refused
  the v3 host under zypper. The gate now runs the loader with `GLIBC_TUNABLES=` cleared.
  Inferred: libzypp sets it, to keep binaries off hwcaps libraries during the transaction.

## OBS and arch `x86_64_v3` (2026-12-08)
- `tools/tw osc api /architectures` on build.opensuse.org lists no `x86_64_v2/v3/v4`
  scheduler arch (i586, x86_64, aarch64, ... only). A repository can't use `x86_64_v3` as
  its arch.
- obs-build passes a spec's `#!BuildTarget:` (or a prjconf `Target:`) to
  `rpmbuild --target` (`/usr/lib/build/build-recipe-spec`, `Build/Rpm.pm`). openSUSE:Factory's
  prjconf already uses it: `%suse_build_hwcaps_libs` expands to
  `#!BuildTarget: x86_64_v3-linux,x86_64-linux` plus
  `#!BuildConstraint: hardware:cpu:flag x86-64-v3`, so one job builds both arches on a v3
  worker (zstd, xz, flac, libjpeg-turbo, lz4, brotli use it). Factory's `Optflags: x86_64_v3`
  is `-march=x86-64-v3 -fcf-protection`.
- Those `x86_64_v3` RPMs never come out of the build: `post-build-checks` (84.87, a
  `Support:` package in every Tumbleweed build root) runs
  `/usr/lib/build/post-mkbaselibs-checks/01-delete-x86_64-subarches` after mkbaselibs. It
  deletes each `x86_64_v[234]` RPM that has an `x86_64` twin (only baselibs'
  `<lib>-x86-64-v3.x86_64` repackages survive; checked with `osc ls -b Archiving zstd
  openSUSE_Factory x86_64`), and on a lone `x86_64_v3` RPM its `find -type d -delete` hits
  a non-empty directory and fails the build. The Tumbleweed oss repo has no `x86_64_v3/`
  directory.
- Locally (`tools/local-build tests/obs-probe/arch`, 2026-12-08): `#!BuildTarget:
  x86_64_v3-linux` + `#!BuildIgnore: post-build-checks` builds and keeps
  `varanus-arch-probe-0.1.0-0.x86_64_v3.rpm` (RPM arch `x86_64_v3`, `-march=x86-64-v3`).
  `Support: !post-build-checks` in a prjconf would do the same project-wide (Build.pm list
  syntax; not tried). Without the BuildIgnore the build fails as above.
- On OBS (2026-12-08, throwaway `home:johnny_swingdice:Varanus:Probe`, repository
  `tumbleweed` arch `x86_64`, steps in `tests/obs-probe/README.md`, project deleted after):

  | Check | Result |
  |---|---|
  | Build with `#!BuildTarget: x86_64_v3-linux` + `#!BuildIgnore: post-build-checks` | succeeded, "build target is x86_64_v3-linux", `-march=x86-64-v3` |
  | Worker CPU (`ld.so --help` in the build) | x86-64-v3 and v2 supported (no v4); no `#!BuildConstraint` was set |
  | Backend keeps the RPMs (`osc ls -b`) | yes: `varanus-arch-probe-0.1.0-1.1.x86_64_v3.rpm` (+ debuginfo, debugsource) |
  | Published to the download mirror | yes, in `<repo>/x86_64_v3/` next to `src/` and `repodata/` |
  | `zypper in` from that repo in a TW container on an x86-64-v4 host | installs and runs |
  | Same with `arch = x86_64` in `/etc/zypp/zypp.conf.d/` (stands in for a pre-v3 CPU) | "No provider of 'varanus-arch-probe' found" |

  So OBS can build and publish RPM arch `x86_64_v3` from an ordinary `x86_64` repository,
  and libzypp hides such packages on systems whose arch isn't v3 (a hard gate). Not tested:
  a worker without v3 (add `#!BuildConstraint: hardware:cpu:flag x86-64-v3` to be safe, as
  Factory does), real pre-v3 hardware, mixing `x86_64` and `x86_64_v3` versions of one
  package, and KIWI images built from such a repository.

## Readable error under the arch gate (2026-12-08)
Run: `docker run --rm -v "$PWD/tests/cpu-check:/t:ro" opensuse/tumbleweed bash /t/arch-gate.sh`.
Empty test RPMs in a local repo: `ananicy-cpp` and the marker `varanus-needs-x86-64-v3-cpu`
built as arch `x86_64_v3`, and noarch meta packages that require them in different ways.
"CPU below v3" is simulated with `arch = x86_64` in `/etc/zypp/zypp.conf.d/` (host is v4).

| Case (`zypper in -D`) | v3+ CPU | Below v3: zypper's problem text |
|---|---|---|
| meta requires marker + `ananicy-cpp` (either order) | resolves | `nothing provides 'ananicy-cpp' needed by ... meta` |
| meta requires `ananicy-cpp` only | resolves | `nothing provides 'ananicy-cpp' ...` |
| **C:** meta requires marker + `(ananicy-cpp if varanus-needs-x86-64-v3-cpu)` | resolves, installs `ananicy-cpp` + marker | `nothing provides 'varanus-needs-x86-64-v3-cpu' needed by ... meta` |
| **D:** meta requires a v3 helper package that requires `ananicy-cpp` | resolves | `nothing provides '<helper>' ...` |
| `zypper in ananicy-cpp` directly | resolves | `No provider of 'ananicy-cpp' found.` |
| `zypper in varanus-cpu-check` (noarch) | resolves | resolves (its `%pretrans` would then refuse) |

- zypper names only one missing dependency per package, and with plain `Requires` it picked
  `ananicy-cpp` over the marker in both orders, so a marker alone doesn't help.
- C names the marker and nothing else: on a CPU below v3 the conditional is skipped, so the
  marker is the only missing dependency. On v3+ the marker is installable and pulls in the
  conditional packages.
- A direct `zypper in <v3 package>` still says only "No provider". Install instructions
  should go through the meta packages.

## Build settings in the prjconf (2026-12-08, local obs-build)
Run: `tools/tw --build bash /work/tests/cpu-check/prjconf-target.sh`. Builds a small spec
with no `#!` lines against `tumbleweed.conf` + `%define _repository x86_64_v3` (the OBS
backend defines it) + `obs/core.prjconf` + this block:

    %if "%_repository" == "x86_64_v3"
    %ifarch x86_64
    Target: x86_64_v3-linux
    Support: !post-build-checks
    Constraint: hardware:cpu:flag x86-64-v3
    %endif
    %endif

| Case | Result |
|---|---|
| Build with the block | "build target is x86_64_v3-linux", `-march=x86-64-v3`, RPM arch `x86_64_v3` |
| `post-build-checks` in the build root | not installed |
| `%ifarch x86_64` in the spec | **does not match** (`_target_cpu` is `x86_64_v3`, `_arch` stays `x86_64`) |
| `%ifarch %{x86_64}` / `%ifarch x86_64_v3` | match (`%{x86_64}` = `x86_64 x86_64_v2 x86_64_v3 x86_64_v4 amd64 em64t`) |
| `ExclusiveArch: x86_64` | **fails**: "Architecture is not included: x86_64_v3" |
| `ExclusiveArch: %{x86_64}` | builds |
| `BuildArch: noarch` with the same target | `noarch` RPM |
| `Constraint:` | can't be checked locally (`queryconfig` has no such query; only the OBS scheduler reads it) |

- `Target:` and `Support: !` work from the prjconf, so the settings can live once in
  `obs/core.prjconf`. `Constraint:` there still has to be confirmed on OBS.
- Specs built in the x86_64_v3 repositories must write `%ifarch %{x86_64}` and
  `ExclusiveArch: %{x86_64}`. A bare `x86_64` silently drops `%ifarch` blocks (e.g. the
  `Requires(pre): varanus-cpu-check`) or fails the build.

## On OBS (2026-12-08)
`obs/core.prjconf` applied to `:Core` at 19:48:53 UTC, together with the marker package.
Repro of the install check (on an x86-64-v3 host):
`docker run --rm -v "$PWD/tests/cpu-check:/t:ro" opensuse/tumbleweed bash /t/repo-install.sh`

| Check | Result |
|---|---|
| `/build/<:Kernel>/x86_64_v3/_buildconfig` | ends with `Target: x86_64_v3-linux`, `Support: !post-build-checks`, `Constraint: hardware:cpu:flag x86-64-v3`: `:Gaming` and `:Kernel` inherit it through the repository path |
| Marker, ananicy-cpp (`:Gaming`) | RPM arch `x86_64_v3`, published under `x86_64_v3/x86_64_v3/` on download.opensuse.org; the old `x86_64/` directory is emptied |
| Builds dispatched before the change (ananicy-cpp 3 s, kernel-cachyos 3 s before it) | kept the old config: plain `x86_64` RPMs, and OBS did **not** rebuild them afterwards. Needed `osc abortbuild` / `osc rebuild` |
| `osc checkconstraints` | 1020 x86_64 workers match, about every x86_64 worker in `/worker/_status`. Unverified: whether a worker below v3 would be refused (there seems to be none) |
| varanus-gaming dry run, this host (x86-64-v3) | resolves, pulls `varanus-needs-x86-64-v3-cpu` and `ananicy-cpp` (exit 0) |
| Same, `arch = x86_64` | `nothing provides 'varanus-needs-x86-64-v3-cpu' needed by ... varanus-gaming-0.3.0-1.1.noarch` (exit 4) |

- An arch-specific package with no binaries gets an empty `-debugsource` RPM; the marker
  now sets `%global debug_package %{nil}`.
- A `trigger_services` step in `.obs/workflows.yml` for a package OBS doesn't have yet made
  the push webhook return 404, so no package synced. Apply the meta first, then add the step.

## Kernel signing under the x86_64_v3 target (2026-12-08, OBS)
kernel-cachyos 7.3.7.2-6.1 built on `:Kernel` with `Target: x86_64_v3-linux` (inherited
from `:Core`). The kernel build wrote `*.x86_64_v3.rpm`. OBS's signing step then rebuilt
them through `pesign-repackage.spec` (pesign-obs-integration 10.2+git20261118.9b25f14).
Repro of the RPM check: `osc getbinaries home:johnny_swingdice:Varanus:Kernel kernel-cachyos
x86_64_v3 x86_64 kernel-cachyos-7.3.7.2-6.1.x86_64.rpm`, extract `vmlinuz`, then
`pesign -S -i vmlinuz` and `sbverify --list vmlinuz`.

| Check | Result |
|---|---|
| Published RPMs | `kernel-cachyos-7.3.7.2-6.1.x86_64.rpm`, `-devel...x86_64.rpm`: arch lost |
| Outer repackage build | "build target is x86_64_v3-linux", `rpmbuild ... --target=x86_64_v3-linux` |
| Inner `rpmbuild -bb repackage.spec` (spec.in line ~350) | no `--target`: builds for the host arch, `x86_64` |
| vmlinuz signing | `kernel-sign-file -i pkcs7 -s vmlinuz.sig ...` (the s390x branch), not `pesign` |
| `pesign -S -i vmlinuz` | "No signatures found." |
| `sbverify --list vmlinuz` | "No signature table present" |
| Last 28 bytes of vmlinuz | `~Module signature appended~` |

- Cause: `pesign-repackage.spec.in` tests a bare `%ifarch %ix86 x86_64 ...` for
  `BuildRequires: pesign` (line 34) and for PE signature injection (line 234). With
  target `x86_64_v3` neither matches (see "Build settings in the prjconf").
- Reported upstream 2026-12-09: https://github.com/openSUSE/pesign-obs-integration/issues/92
- Fix chosen: `obs/kernel.prjconf` sets `Target: x86_64-linux` for `:Kernel`
  (decisions.md "CPU check"). Local check: obs-build's `queryconfig target` on
  tumbleweed.conf + core.prjconf + kernel.prjconf gives `x86_64-linux` (core alone:
  `x86_64_v3-linux`). Confirmed on OBS (7.3.7.2-6.2, 2026-12-09): "build target is
  x86_64-linux", compile lines still `-march=x86-64-v3`, RPMs `x86_64`, and vmlinuz has a
  PE signature (`pesign -S` and `sbverify --list`: signer "home:johnny_swingdice OBS Project").
- Unverified: whether this vmlinuz still boots without Secure Boot (trailing data after
  the PE image). Not tested; the x86_64 rebuild replaces it.

## KIWI images from the `x86_64_v3` repositories (2026-12-09, local kiwi-ng and OBS)
Run: `docker run --rm --privileged -v "$PWD/tests/kiwi-v3:/t:ro" opensuse/tumbleweed bash /t/test.sh`
(`--privileged`: kiwi bind-mounts /dev, /proc and /sys into the image root). kiwi-ng
10.3.11, host loader: x86-64-v3 supported (no v4). `tests/kiwi-v3/config.kiwi` uses
Tumbleweed oss + non-oss and the published `:Core` and `:Gaming` `x86_64_v3` repositories,
`patternType="onlyRequired"`, and runs `kiwi-ng system prepare` for each case.

| Case | Result |
|---|---|
| K1: profile `full` (`varanus-gaming`), no `--target-arch` | ok; `varanus-gaming.noarch`, `varanus-needs-x86-64-v3-cpu.x86_64_v3`, `ananicy-cpp.x86_64_v3` (2 `x86_64_v3` + 887 `x86_64` RPMs in the root) |
| K2: profile `light` (marker + `ananicy-cpp`), `--target-arch x86_64` | fails: "No provider of 'ananicy-cpp' found.", same for the marker |
| K3: profile `light`, `--target-arch x86_64_v3` | ok; both installed as `x86_64_v3` |

- kiwi writes its own zypp config (`ZYPP_CONF`, `kiwi/repository/zypper.py`) and sets
  `arch` in it only when given `--target-arch`. Without it, libzypp detects the arch from
  the CPU the build runs on, as on an installed system, so the v3 packages install on a v3+
  host. `--target-arch x86_64` hides them, the same gate as on a CPU below v3 (K2).
- Build setup found along the way: under `onlyRequired`, kiwi's system phase picks
  `systemd-mini`/`udev-mini` (uninstallable outside build roots: "nothing provides
  'this-is-only-for-build-envs'") unless the image lists `systemd` and `udev`. The bootstrap
  needs `ca-certificates-mozilla` for https repositories in the chroot phase. Our real image
  descriptions need both.
- Read in obs-build (build 20260901, `build-recipe-kiwi`): the recipe passes
  `--target-arch` (and runs `kiwi system crossprepare` first) only when the build target
  is not native. On an x86_64 worker native means `x86_64:i686:i586:i486:i386`
  (`extend_build_arch`), so the `Target: x86_64_v3-linux` from `obs/core.prjconf` puts an
  image through the cross path. On OBS that fails (see "On OBS" below).

### On OBS (2026-12-09)
Throwaway `home:johnny_swingdice:Varanus:ImageProbe`, repository `images` (x86_64) with a
path to `:Gaming` `x86_64_v3`, package `varanus-kiwi-probe` (`tests/obs-probe/kiwi`:
`obsrepositories:/`, image packages marker + `ananicy-cpp`, type tbz). Steps in
`tests/obs-probe/README.md`; project deleted after.

| Run | prjconf / description | Result |
|---|---|---|
| 1 | `Type: kiwi`, `Constraint: hardware:cpu:flag x86-64-v3` | failed: "build target is x86_64_v3-linux", then `kiwi system crossprepare --target-arch x86_64_v3` → `KiwiCommandNotLoaded: Command "crossprepare" not found` |
| 2 | + `Target: x86_64-linux` | "build target is x86_64-linux"; the build got 2 packages each from `:Core` and `:Gaming` `x86_64_v3`; failed in bootstrap: "No provider of 'zypper' found" |
| 3 | + `zypper` in the bootstrap packages | succeeded. Image `.packages`: `ananicy-cpp` and `varanus-needs-x86-64-v3-cpu` arch `x86_64_v3` (from `obs://.../Varanus:Gaming/x86_64_v3` and `:Core`), 70 `x86_64`, 8 `noarch` |

- Why run 1 got the v3 target though the repository is named `images`: OBS evaluates each
  path project's prjconf with that project's own repository name. The merged config
  (`osc api /build/<prj>/images/_buildconfig`) has `### from ...:Core` followed by
  `%define _repository x86_64_v3`, so `:Core`'s `%if "%_repository" == "x86_64_v3"` block
  (Target, Constraint, `Support: !post-build-checks`) applies to every repository that
  paths to it. The image project's own `Target: x86_64-linux`, which comes later, wins.
- The scheduler resolves `x86_64_v3` binaries for an `x86_64` image job (runs 2 and 3), as
  read from OBS sources (perl-BSSolv sets no arch on the pool).
- kiwi on OBS installs only what the scheduler expanded from the description. zypper isn't
  added for the bootstrap phase by itself, so the description has to list it.
- Worker CPU: `config.sh`'s loader check printed nothing (no `grep` in the minimal image).
  Inferred: the worker was v3+, since libzypp in the image root installed the
  `x86_64_v3` RPMs, and the prjconf constrains to `x86-64-v3` workers.

## Sources
- `rpm --showrc` and `/usr/lib/rpm/rpmrc` in the container (arch_compat for x86_64_v2/3/4).
- `/var/log/zypper.log` (Arch.cc `_autoDetectSystemArchitecture`).
- `tools/tw-pkg info patterns-glibc-hwcaps-x86_64_v3` (20230201-3.7).
- kiwi-ng 10.3.11 in the tools container: `kiwi/repository/zypper.py` (`_target_arch`
  → zypp `arch`), `kiwi/system/prepare.py`.
- obs-build 20260901: `/usr/lib/build/build-recipe-kiwi` (`--target-arch`, `crossprepare`),
  `/usr/lib/build/common_functions` (`check_native_arch`, `extend_build_arch`).
- https://github.com/openSUSE/open-build-service/blob/master/src/backend/BSSched/BuildJob/KiwiImage.pm
  and https://github.com/openSUSE/perl-BSSolv/blob/master/BSSolv.xs (no `setarch` on the pool), read 2026-12-09.
