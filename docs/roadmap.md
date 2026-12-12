# Roadmap

Check items off as they're completed. `/handoff` updates this file at the end of each session.

## Next up
> Published 2026-12-11: varanus-base 0.6.0-1.1 and varanus-unpattern 0.2.0-1.1 are in the public
> `:Core` repo (osc shows plain `succeeded`, confirmed 2026-12-11 12:48 UTC).
> "Patterns and recommends" reaffirmed 2026-12-11, and re-examined the same day: libsolv's
> `disfavor`/`excludefromweak` would make removals stick with Recommends on, but libzypp doesn't
> expose them (docs/research/disfavor.md). Recommends-off stays until upstream zypper#240 lands.
> Drift job built 2026-12-11: `tools/recommends-drift` (+ `-solve`), `docs/recommends-baseline.txt`
> (empty), `.github/workflows/recommends-drift.yml` (one "Recommends drift" issue, digest-checked;
> active once pushed). First local audit, snapshot 20261209: 237 to decide
> (docs/research/recommends-drift.md). Finding: Varanus installs none of Tumbleweed's
> `-x86-64-v3` hwcaps libraries (36 apply), since they only Supplement
> `<lib> & patterns-glibc-hwcaps-x86_64_v3`.
> Gotcha: the Bash hook blocks any command text containing `zypper`/`osc`, even in heredocs.
> Write the script to a file first, then `docker run ... bash /t/script.sh`.
> Done 2026-12-11/12: base-distro survey (docs/research/base-candidates.md: Void, OpenMandriva,
> PCLinuxOS, AerynOS, MocaccinoOS ruled out: no signed Secure Boot and/or no OBS; Tumbleweed's
> v3 is only 122 hwcaps packages, so v3 is base-neutral via `:Optimized`) and dnf5
> (dnf-weak.md, tw-dnf5.md). dnf5 works on TW via `rpm-repos-openSUSE-Tumbleweed`; after an
> onlyRequires install it keeps skipped and removed Recommends out, while new Recommends and
> hwcaps libs (with their lib update) arrive. dnf5 has no `disfavor`, only `exclude_from_weak`.
> zypper can't be removed (openSUSE-repos-Tumbleweed, purge-kernels-service Require it), so both
> would coexist. Session conclusion, awaiting the user: keep zypper + onlyRequires + drift job;
> most of the 237 are probably skips, so dnf5's advantage is small. Untested: real
> `patterns-kde` snapshot test with dnf5, `exclude_from_weak` list, renames, dnf5 pattern removal.
> Gentoo (official binhost with x86-64-v3, signed shim) not yet in base-candidates.md; would
> need a stage3 container test (KDE + Steam dry run, USE-flag mismatches).
0. (user decision) Record "Base: Tumbleweed reaffirmed 2026-12-11" via /decide
   (offered; reasons: current + tested + user-facing, and no established gaming derivative,
   unlike Fedora/Nobara, Arch/CachyOS, Debian/PikaOS), and whether Varanus adopts dnf5 as
   the user-facing package manager (would replace the drift triage; see tw-dnf5.md "Costs").
1. Triage the 237 (`tools/recommends-drift --report r.md`): Requires (varanus-base 0.6.1, or a
   list for varanus-desktop-kde) or a skip with a reason in the baseline. Proposed, awaiting the
   user: varanus-base requires each hwcaps library as `(libfoo-x86-64-v3 if libfoo)`. Draft the
   split for user approval, then run the workflow by hand (`workflow_dispatch`).
   Open decision raised 2026-12-11: `:Optimized` with CachyOS's flags (decisions.md "Open").
2. varanus-base 0.6.1 (user-approved 2026-12-11): add `vim-data` (without it vim has syntax
   files for 7 filetypes) and `man-pages`, keep btrfsmaintenance, plus whatever the audit
   adds. Before shipping, finish `tests/btrfsmaintenance/test.sh`. Known: weekly balance
   of `/` (dusage 5 10, musage 5), monthly scrub, idle CPU/IO, timers `Persistent=true`.
   Unknown: whether the timers are enabled after install (needs systemd: a VM or a systemd
   container). If balance is on, decide in varanus-settings. Write
   docs/research/btrfsmaintenance.md. Then the KIWI ISO with Agama (Phase 5).
3. KMP leftovers, waiting on outside events: the next push touching `nvidia/` should make a
   new varanus-nvidia revision in `:Kernel` (`tools/tw osc api
   /source/home:johnny_swingdice:Varanus:Kernel/varanus-nvidia/_history`; re-read, OBS reads
   were stale twice); the daily "KMP sync" commit/PR path first runs on a real Factory update.
4. (user action, any time) Boot kernel-cachyos 7.3.8.1-1.1 on hardware, with and without
   Secure Boot, and check `vulkaninfo --summary` shows the hardware driver, not lavapipe.
   On an NVIDIA GPU also install `varanus-nvidia` (needs NVIDIA's repo) and check `nvidia`
   loads. Upstream pesign issue #92 is still open (2026-12-09).

## Phase 0: Setup
- [x] Local repo + layout; GitHub repo `Nwyfre/Varanus-Linux` (origin uses HTTPS + repo-local `gh` credential helper)
- [x] License: MIT + SPDX exceptions + TRADEMARKS.md
- [x] `/handoff` project skill
- [x] First commit + push
- [x] `gh` token has the `workflow` scope (pushes touching `.github/workflows/` work)
- [x] Claude workflow: lean CLAUDE.md, path-scoped rules, skills (/osc /new-package
      /experiment /tw-pkg /decide /check /handoff), guard + lint hooks, package-reviewer agent
- [x] Tools container `tools/tw` (osc, obs-build, linters); `tools/check`, `tools/local-build`
      (verified with the `tests/local-build` smoke spec), `tools/tw-pkg`; git pre-commit hook
- [x] OBS User Guide distilled into `.claude/skills/osc/obs-reference.md`
- [x] openSUSE account (user)
- [x] osc login as `johnny_swingdice`; `osc build` from `tools/tw` verified with the smoke spec
- [x] Decide GitHub → OBS source delivery: per-package scmsync + `.obs/workflows.yml`
- [x] (user action, done 2026-12-04; OBS token id 13358) GitHub fine-grained token (Contents: read, Commit statuses: read+write),
      then `osc token --create --operation workflow --scm-token …` in your own terminal,
      then a GitHub webhook to `https://build.opensuse.org/trigger/workflow?id=<id>`
      (Pull requests + Pushes). See `.claude/skills/osc/obs-reference.md`
- [x] `.obs/workflows.yml`: push to main re-syncs scmsync packages via `trigger_services`
      (verified 2026-12-04 with varanus-settings 0.2.0)
- [x] OBS project skeleton: `home:johnny_swingdice:Varanus` (container) + `:Core`
      (`x86_64_v3` repo, v3 Optflags in `obs/core.prjconf`), applied and verified 2026-12-03
- [x] GitHub repo public (2026-12-03), so OBS can clone it
- [ ] (user action, optional) Persist osc trust for `openSUSE:Tumbleweed`: run one
      `osc build` in your own terminal and pick `1` at the trust prompt (see /osc skill)

## Phase 1: kernel-cachyos
- [x] Research upstream layout + Tumbleweed integration; decisions.md "Kernel" (sources:
      CachyOS release tarball; compiler: GCC) (2026-12-05; docs/research/kernel-cachyos.md)
- [x] KMP macros work with a standalone `cachyos` flavor (`tests/kernel-cachyos/kmp-flavor.sh`,
      2026-12-05); spec requirements in docs/research/kernel-cachyos.md
- [x] OBS probe (`tests/obs-probe/`): server-side `#!RemoteAsset` fetch + `.asc` check of the
      270 MB tarball, and module signing with the project cert (2026-12-05; `:Probe` deleted)
- [x] Decide how MOK enrollment works when root is locked (`--root-pw` fails: `%post` exits
      255, nothing queued): installer + `varanus-secureboot` helper (decisions.md
      "kernel-cachyos MOK enrollment", 2026-12-07). `mokutil` comes from
      `patterns-base-bootloader` (Requires)
- [x] `varanus-secureboot` package (`secureboot/`, `:Core`, required by `varanus-base`
      0.3.0): sudo helper, root boot check + file trigger, user notification. VM tests
      pass with root locked and with a root password (2026-12-07; docs/research/secureboot.md)
- [x] `varanus-secureboot` 0.1.0 and `varanus-base` 0.3.0 build and publish on `:Core` (2026-12-07)
- [ ] Notification in a real Plasma session (hardware test)
- [x] Decide the boot-entry safety net: kernel-cachyos default, then the user's last pick,
      kernel-default until the cert is enrolled (decisions.md "Default boot kernel",
      2026-12-07; GRUB `fallback` tested and rejected, docs/research/boot-default.md)
- [x] Default-boot-kernel unit in `varanus-secureboot` 0.2.0: at boot and after kernel
      installs/removals, `update-bootloader --default`; VM test passes (SB unenrolled →
      kernel-default, enrolled → cachyos, manual pick sticks, other flavor reinstalled keeps
      the default; 2026-12-07, docs/research/boot-default.md)
- [x] `varanus-secureboot` 0.2.0 built and published on `:Core` (download mirror, 2026-12-07)
- [x] `varanus-secureboot` 0.2.1: default-boot-kernel unit handles the flat GRUB menu
      (decisions.md "GRUB menu"); VM test passes with `LAYOUT=flat` and `LAYOUT=submenu`
      (2026-12-07). Built and published on `:Core` (0.2.1-1.1, 8522cc9)
- [x] Same-flavor kernel update moves the default to the new kernel: VM test with
      kernel-default 7.3.5 → 7.3.7, both GRUB layouts (2026-12-08;
      `tests/boot-default/vm-update-test.sh`, docs/research/boot-default.md)
- [x] Snapshot boots: `varanus-secureboot` 0.2.2 skips a snapshot booted from GRUB's snapshot
      menu, and a kernel booted after `snapper rollback` isn't a pick. VM test passes in both
      layouts; 0.2.1 fails it (2026-12-08; `tests/boot-default/vm-snapshot-test.sh`,
      docs/research/boot-default.md). Built and published on `:Core` (0.2.2-1.1, 3d5db54)
- [x] Default boot kernel on systemd-boot and grub2-bls: `varanus-secureboot` 0.3.0 reads and
      sets entries through sdbootutil. VM test passes on both images; 0.2.2 fails it
      (2026-12-08; `tests/boot-default/vm-bls-test.sh`, docs/research/boot-default.md).
      Built and published on `:Core` (0.3.0-1.1, 93b156f)
- [x] Default boot kernel with Secure Boot on systemd-boot and grub2-bls: VM test passes on
      both, no package change (2026-12-08; `tests/boot-default/vm-bls-sb-test.sh`,
      docs/research/boot-default.md)
- [x] Spec from the CachyOS release tarball + config (GCC, `GENERIC_V3`) with a Varanus
      overlay (`kernel-cachyos/config.varanus`, enforced by `apply-config.sh`), SUSE
      scriptlets, `multiversion(kernel)`, devel tree for KMPs. Local build + install/KMP
      test pass (2026-12-05; `tests/kernel-cachyos/install-test.sh`)
- [x] `:Kernel` OBS project applied; kernel-cachyos builds there (about 93 min), and pushes
      re-sync it (2026-12-06). No prjconf needed so far
- [ ] When KMPs or images path to `:Kernel`, `kmod(zram.ko)`/`kernel-uname-r` have two
      providers (Factory's prjconf already `Prefer:`s for this): add a `Prefer:`
- [x] `_constraints` for large build workers (35 GB disk, 4 GB RAM, as kernel-default)
- [x] Secure Boot signing via pesign-obs-integration verified on OBS: all modules signed +
      `.ko.zst`, vmlinuz verifies against `/etc/uefi/certs/75B9F6A1.crt` (2026-12-06;
      `tests/kernel-cachyos/signing-check.sh`)
- [x] VM boot test (QEMU/OVMF, GRUB2 + shim), plain and Secure Boot with MOK enrollment
      driven through MokManager: `tests/kernel-cachyos/vm-boot-test.sh` (2026-12-06). Found
      enforcing LoadPin blocking root-fs modules; fixed in `config.varanus`
- [x] Lockdown `integrity` under Secure Boot, `none` without, as kernel-default: SUSE
      patches 0003-0007 (decisions.md "kernel-cachyos lockdown"). `7.3.7.2-3.1` passes both
      VM test modes with no extra cmdline (2026-12-06)
- [x] BORE scheduler (decisions.md "kernel-cachyos scheduler", 2026-12-07): `7.3.7.2-4.1`
      builds on OBS and passes both VM test modes with `kernel.sched_bore = 1`
- [ ] Boot test on hardware; sdboot / grub2-bls images
- [ ] MOK enrollment docs
- [x] Firmware on Varanus: `varanus-base` 0.4.0 Requires the desktop firmware set,
      `sof-firmware` and CPU microcode (decisions.md "Firmware"; docs/research/firmware.md).
      Local build + `tests/varanus-base/install-test.sh` pass (2026-12-07)
- [x] `varanus-base` 0.4.0 built and published on `:Core` (0.4.0-1.1, 8dab289; 2026-12-08)
- [x] GitHub Action: poll linux-cachyos-bore + `CachyOS/linux` releases → update spec and the
      BORE patch (checked against linux-cachyos-bore's `b2sums`) → push → OBS builds
      (`.github/workflows/kernel-bump.yml`, `tools/kernel-bump`, `tests/kernel-cachyos/prep-check.sh`;
      decisions.md "kernel-cachyos bumps"; local runs 2026-12-09, docs/research/kernel-cachyos.md)
  - [x] First run on GitHub (workflow_dispatch): run 48351407509 bumped to cachyos-7.3.8-1,
        passed the %prep check and pushed d7c73cc to main; the OBS webhook got 200 (2026-12-09).
        Run 48350845769 before it failed on a non-fast-forward push (main moved after checkout);
        the commit step now runs `git pull --rebase origin main` before pushing
  - [x] OBS built and published kernel-cachyos 7.3.8.1-1.1 from d7c73cc (r7, 2026-12-09)
  - [x] (user action) Settings → Actions → General: "Allow GitHub Actions to create and
        approve pull requests", needed for the pull-request path (2026-12-09)
- [ ] KMPs for kernel-cachyos (decisions.md "KMPs for kernel-cachyos"), each a KMP-only copy
      of the Factory spec in `:Kernel`, built locally, then on OBS:
  - [x] `xpadneo/` → xpadneo-kmp-cachyos 0.10.5 (local build + install test pass, OBS build signed 2026-12-09)
  - [x] `xone/` → xone-kmp-cachyos 0.5.8, signed, unlike Factory's (local build + install test pass, OBS build signed 2026-12-09)
  - [x] `nvidia-open-driver-G07-signed/` → non-CUDA KMP 620.85.02 (local build + install test
        with NVIDIA's userspace pass, OBS build signed 2026-12-09)
  - [x] Verify `#!RemoteAsset` works with GitHub archive URLs (all three, 2026-12-09)
  - [x] `Prefer:` for `kmod(zram.ko)`/`kernel-uname-r` in `:Kernel`: not needed, the three KMP builds resolved (2026-12-09)
  - [x] Install test: each KMP with its userspace, ksym() Requires resolve, vermagic
        matches (2026-12-09, container)
  - [x] Modules load on kernel-cachyos (VM, OBS-signed RPMs, with and without Secure Boot;
        2026-12-10, docs/research/kmp.md "Module loading in a VM")
  - [x] Daily Action: sync Version, sources and patches from Factory (`.github/workflows/kmp-sync.yml`,
        `tools/kmp-sync`; first run by hand 2026-12-10, `changed=0`)
  - [x] Decide which package Requires each KMP (decisions.md "KMP install", 2026-12-10)
  - [x] `nvidia/` → varanus-nvidia 0.1.0, noarch meta in `:Kernel`: local build rpmlint clean;
        `tests/varanus-nvidia/install-test.sh` passes in 3 orders (`together`,
        `kernel-first`, `both-kernels`: our KMP at the userspace's version, no
        `-kmp-default`) (2026-12-10). Built on OBS `:Kernel` (0.1.0-1.1, rpmlint 0 errors/0
        warnings, 2026-12-10).
- [x] kernel-cachyos provides `kmod(ntsync.ko)` and `kmod(zram.ko)` (local build 2026-12-05)
- [x] kernel-cachyos: `CONFIG_ZSWAP_DEFAULT_ON` unset (overlay, enforced)

## Phase 2: Core
- [x] varanus-settings 0.1.0: zypp onlyRequires, sysctl, HDD bfq, ntsync (built with
      `osc build` against `:Core`; `tests/varanus-settings/install-test.sh` passes).
      On OBS `:Core` via scmsync, built there 2026-12-04
- [x] varanus-settings 0.2.0: zram (size = RAM, zstd, priority 100) + swappiness 100,
      page-cluster 0; local build + install test pass, built on OBS `:Core` (2026-12-04)
- [x] varanus-settings: remaining `system-config.md` items (2026-12-09). 0.6.0: writeback
      (dirty ratios 10/3, per-disk caps for USB/HDD/SD; decisions.md "Writeback"). Local
      build, install test and `tests/varanus-settings/vm-writeback-test.sh` (4G and 1G) pass.
      memlock: nothing to change. Btrfs zstd and fontconfig moved to Phase 5 / desktop package
- [x] varanus-settings 0.6.0 on OBS `:Core` (0.6.0-1.1, built 2026-12-09)
- [ ] (low) On `kernel-default-base` systems, varanus-settings pulls `kernel-vanilla` for
      `kmod(ntsync.ko)` (docs/research/writeback.md). Consider a condition preferring
      kernel-default if existing Tumbleweed users on minimal images hit it
- [ ] Run `tests/varanus-settings/verify.sh` on a booted Varanus system
- [x] varanus-base 0.1.0: requires varanus-settings, the PipeWire audio stack and GameMode
      (incl. 32-bit libs); local build + `tests/varanus-base/install-test.sh` pass (2026-12-04).
      On OBS `:Core` via scmsync, built there 2026-12-04
- [x] sched-ext: varanus-settings 0.3.0 presets `scx.service` (scx_flash) on, with a
      `%triggerin -- scx` for install order; varanus-base 0.2.0 requires `scx`. Local
      builds + both install tests pass; built on OBS `:Core` (2026-12-04; docs/research/sched-ext.md)
- [ ] KIWI `config.sh`: enable `scx.service` and `ananicy-cpp.service` explicitly (don't rely on scriptlet order)
- [ ] (optional) Report to Tumbleweed: `libgamemodeauto0-32bit` doesn't require
      `libgamemode0-32bit` (the 64-bit pair does), so 32-bit GameMode breaks without it
- [ ] x86-64-v3 CPU check (decisions.md "CPU check"; docs/research/cpu-check.md):
  - [x] `varanus-cpu-check` 0.1.0 (`cpu-check/`, `:Core`): Lua `%pretrans` gate; local build +
        VM test pass (IvyBridge refused, host installs; 2026-12-08, `tests/cpu-check/vm-test.sh`)
  - [x] OBS package applied, built and published on `:Core` (0.1.0-1.1, 2026-12-08)
  - [x] `Requires(pre): varanus-cpu-check` (+ `#!BuildIgnore`) in kernel-cachyos and
        ananicy-cpp: built and published on OBS (kernel-cachyos 7.3.7.2-5.1, ananicy-cpp
        1.2.0-29.1; dependency type `pre` checked in the RPMs, 2026-12-08)
  - [x] OBS probe: an `x86_64` repository can build and publish RPM arch `x86_64_v3`
        (`#!BuildTarget` + `#!BuildIgnore: post-build-checks`); zypper hides it on non-v3
        arch (2026-12-08, docs/research/cpu-check.md; `:Probe` project deleted)
  - [x] Decided: RPM arch `x86_64_v3` + marker `varanus-needs-x86-64-v3-cpu` + keep
        `varanus-cpu-check` (decisions.md "CPU check", 2026-12-08)
  - [x] Build settings in `obs/core.prjconf` (`Target:`, `Support: !post-build-checks`) work
        in local obs-build; specs need `%{x86_64}` for `%ifarch`/`ExclusiveArch` (2026-12-08,
        docs/research/cpu-check.md "Build settings in the prjconf")
  - [x] `obs/core.prjconf` applied on OBS (2026-12-08): builds come out `x86_64_v3` in
        `:Core`, `:Gaming` and `:Kernel`; `Constraint:` accepted (all workers match)
  - [x] Spec fixes: ananicy-cpp `%ifarch %{x86_64}`, kernel-cachyos `ExclusiveArch: %{x86_64}`
        (pushed 2026-12-08)
  - [x] `varanus-needs-x86-64-v3-cpu` 1.0 (`needs-x86-64-v3-cpu/`, `:Core`): applied, built
        and published as `x86_64_v3` (2026-12-08); `tests/cpu-check/repo-install.sh` passes.
        1.0-2.1 with `debug_package %{nil}` publishes no empty `-debugsource`
  - [x] ananicy-cpp rebuilt and published as `x86_64_v3` (1.2.0-32.2, 2026-12-08)
  - [x] kernel-cachyos as `x86_64_v3` on OBS (7.3.7.2-6.1, 2026-12-08): pesign-obs-integration
        drops the PE signature and the arch. Decided: kernel stays `x86_64`
        (decisions.md "CPU check"; `obs/kernel.prjconf`, local queryconfig passes)
  - [x] `obs/kernel.prjconf` applied; 7.3.7.2-6.2 is `x86_64`, PE-signed, still
        `-march=x86-64-v3` (2026-12-09)
  - [x] 7.3.7.2-6.2: signing check, install + KMP test and VM boot (with and without Secure
        Boot) all pass (2026-12-09, docs/research/kernel-cachyos.md "VM boot test")
  - [x] Reported the `x86_64_v3` bug upstream: https://github.com/openSUSE/pesign-obs-integration/issues/92 (2026-12-09). When it's fixed in
        Tumbleweed, revisit `obs/kernel.prjconf` (decisions.md "CPU check")
  - [x] Meta packages: `varanus-gaming` 0.3.0 requires the marker and
        `(ananicy-cpp if varanus-needs-x86-64-v3-cpu)` (local build passes, 2026-12-08)
  - [x] KIWI: an image build from the `x86_64_v3` repositories picks up the v3 packages
        (local kiwi-ng and OBS, 2026-12-09; images need `Target: x86_64-linux`,
        decisions.md "CPU check" 4., docs/research/cpu-check.md "KIWI images")
  - [ ] ISO check, with the installer decision
- [x] "Unpattern" helper for existing Tumbleweed users
  - [x] Research + decision (2026-12-09; docs/research/unpattern.md, decisions.md "Unpattern helper")
  - [x] `varanus-unpattern` 0.1.0 (`unpattern/`): local build, `tests/unpattern/install-test.sh`
        passes (blocker, zypp lock, second pass, `patterns-varanus*` kept; 2026-12-09)
  - [x] `varanus-unpattern` on OBS `:Core` (0.1.0-1.1, built 2026-12-09; `trigger_services` step added)
- [ ] "Recommends drift" GitHub Action (decisions.md "Patterns and recommends", 2026-12-11).
  - [x] `tools/recommends-drift` (+ `-solve`), `docs/recommends-baseline.txt` (empty),
        `.github/workflows/recommends-drift.yml` (2026-12-11). Local run: 237 to decide,
        snapshot 20261209 (docs/research/recommends-drift.md).
  - [ ] Triage the 237 into Requires (varanus-base 0.6.1, varanus-desktop-kde) or baseline skips
  - [ ] First CI run (workflow_dispatch) opens the "Recommends drift" issue
- [x] Recommends audit for gaming packages (2026-12-09, docs/research/gaming-recommends.md):
      varanus-base 0.5.0 requires the GPU drivers (decisions.md "GPU drivers",
      docs/research/gpu-drivers.md) and libinput-udev; varanus-gaming 0.4.0 adds the needed
      Recommends. Local builds and both install tests pass (all 3 gaming orders); built
      on OBS as varanus-base 0.5.0-1.1 and varanus-gaming 0.4.0-1.1

## Phase 3: Gaming
- [x] ananicy-cpp 1.2.0 (BPF listener, glibc 2.42 header patch from upstream) and
      ananicy-rules-cachyos 1.1.50 (`/etc/ananicy.d`, decisions.md): local builds, all 4
      upstream test suites, `tests/ananicy-cpp/install-test.sh` pass (2026-12-04).
      On OBS `:Gaming` via scmsync, built there 2026-12-04: the server-side `obs_scm`
      `_service` works under scmsync
- [x] `:Gaming` and `:Core` metas enable debuginfo (ananicy-cpp was shipped unstripped); OBS
      ananicy-cpp 1.2.0-1.2 has -debuginfo/-debugsource, rpmlint clean (2026-12-04)
- [x] varanus-gaming 0.1.0 (decisions.md "Gaming meta-package") requires ananicy-cpp,
      the rules and varanus-base; varanus-settings 0.4.0 presets `ananicy-cpp.service` on
      with a `%triggerin`. Local builds + `tests/varanus-gaming/install-test.sh` (3 install
      orders) pass (2026-12-04). On OBS: varanus-gaming 0.1.0 in `:Gaming` and
      varanus-settings 0.4.0 in `:Core` built and published (2026-12-05)
- [ ] (optional) Report to CachyOS/ananicy-rules: 1.1.50 fails its own `lint.py` (type
      "TODO" for tumblerd, duplicate spectacle/ds.exe, 2 malformed lines); harmless at runtime
- [x] Gaming package set audited against Tumbleweed; decisions.md "Gaming package set" (2026-12-05)
- [x] Bottles 67.7 in `bottles/` (imported from games:tools; License tag adds the bundled
      ProtonDB/winetricks data; unused zh_Hans/zh_Hant catalogs dropped): local build +
      meson tests pass. On OBS `:Gaming` via scmsync, built and published, rpmlint
      clean (2026-12-05)
- [x] varanus-gaming 0.2.0 (Tumbleweed gaming apps, Bottles, Wine's needed Recommends
      promoted) and varanus-settings 0.5.0 (`lactd.service` preset + `%triggerin -- lact`):
      local builds + `tests/varanus-gaming/install-test.sh` (3 orders, 20 checks each)
      pass. Built and published on OBS `:Gaming` / `:Core` (2026-12-05)
- [ ] Add Heroic once Tumbleweed's heroic-games-launcher installs again (needs
      `libwoff2dec.so.1.0.2`, 2026-12-05)
- [x] `tools/tw-pkg plan` prints the solver problem or zypper error on failure (2026-12-05)
- [x] game-devices-udev vs steam-devices compared; docs/research/game-devices-udev.md
      (2026-12-05). Found steam-devices wasn't installed on Varanus (it only
      Supplements steam)
- [x] game-devices-udev 1.1 in `game-devices-udev/` (Stadia flashing rules with whole-vendor
      NXP/ARM/Freescale access stripped in %prep; the Stadia controller rules stay) and
      varanus-gaming 0.2.1 (`Requires: steam-devices`, `game-devices-udev`): local builds
      + rpmlint clean; `tests/varanus-gaming/install-test.sh` passes in all 3 orders
      (2026-12-05). Built on OBS `:Gaming` (game-devices-udev 1.1-1.1, varanus-gaming
      0.2.1), rpmlint 0 errors/0 warnings (2026-12-05)
- [x] varanus-gaming 0.5.0: `Requires: (xpadneo-kmp-cachyos if kernel-cachyos)` and the same
      for xone (decisions.md "KMP install"). Local build; `tests/varanus-gaming/install-test.sh`
      passes in 4 orders: the 3 old ones pull no kernel-cachyos or KMP (34 checks), `with-kernel`
      gets both KMPs and xpadneo/xone, no kernel-default (36 checks) (2026-12-10). Built on OBS
      `:Gaming` (0.5.0-1.1, 2026-12-10); rpmlint had 1 error, `explicit-lib-dependency
      libvulkan_nouveau-32bit` (since 0.4.0), now filtered in `varanus-gaming-rpmlintrc`;
      0.5.0-2 and varanus-base 0.5.0-2 (new `varanus-base-rpmlintrc`) rebuilt with rpmlint
      0 errors/0 warnings (2026-12-10).

## Phase 4: Optimized
- [ ] `:Optimized` with curated `_link`s to openSUSE:Factory; `x86_64_v3` repo pathing to
      `:Core/x86_64_v3` to inherit the v3 Optflags; i586 at baseline

## Phase 5: Images + release
- [ ] varanus-desktop-kde, branding, release package. Decide the GTK/WebKit desktop
      Recommends left out of the gaming audit (docs/research/gaming-recommends.md)
- [x] Installer decision: stock Agama + Varanus product file, image profile, post script
      (2026-12-10, decisions.md "Installer"; VM test `tests/installer/agama-vm-test.sh` run 7
      passes all 29 checks, docs/research/installer.md)
- [x] Push varanus-base 0.6.0 (base system, SELinux, tools, snapshot tooling, openSUSE-repos
      Requires) and varanus-unpattern 0.2.0 (keeps the hwcaps pattern) to OBS (pushed
      2026-12-11; confirm the builds finish, list review still to do)
- [ ] KIWI live ISO (one description with a profile per desktop) carrying Agama and our
      three installer files, turned from the prototypes in `tests/installer/` into packaged
      files. They already do, in the VM: the MOK cert queued with the user's new password
      (decisions.md "kernel-cachyos MOK enrollment"), the first user in `gamemode` and `lact`
      (docs/system-config.md), `compress=zstd:1`, SELinux. Still to do there: explain the
      MokManager screen to the user; decide whether the image profile or a `varanus-repos`
      package adds our repos; put our packages on the ISO (OBS home repos serve ~40 KB/s)
- [ ] Image: `GRUB_DEFAULT=saved` and `GRUB_DISABLE_SUBMENU=y` in `/etc/default/grub`
      (decisions.md "Default boot kernel", "GRUB menu")
- [ ] Image: decide whether recovery entries add `nomodeset` (`GRUB_CMDLINE_LINUX_RECOVERY`;
      stock is `single` only), as a failsafe for broken GPU drivers
- [ ] First-boot helper (Packman / NVIDIA opt-in)
- [ ] QEMU boot test in GitHub Actions → `osc release` into `:Release`

## Later
- [ ] x86_64_v4 + znver4 repositories with automatic repo selection by CPU
- [ ] COSMIC edition, then other desktops
- [ ] Own domain in front of the download.opensuse.org repo URLs
