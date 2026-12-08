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

## OBS and arch `x86_64_v3` (2026-12-08, not finished)
- `tools/tw osc api /architectures` on build.opensuse.org lists no `x86_64_v2/v3/v4`
  scheduler arch (i586, x86_64, aarch64, ... only). A repository can't use `x86_64_v3` as
  its arch.
- Still to probe (needs a throwaway `:Probe` project, as `tests/obs-probe/`): whether a
  package in an `x86_64` repository can produce RPMs with arch `x86_64_v3` (rpmbuild
  `--target`, `BuildArch:` or prjconf), whether the worker's own CPU level blocks that, and
  whether OBS publishes such RPMs.

## Sources
- `rpm --showrc` and `/usr/lib/rpm/rpmrc` in the container (arch_compat for x86_64_v2/3/4).
- `/var/log/zypper.log` (Arch.cc `_autoDetectSystemArchitecture`).
- `tools/tw-pkg info patterns-glibc-hwcaps-x86_64_v3` (20230201-3.7).
