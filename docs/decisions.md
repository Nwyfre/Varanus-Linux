# Decisions

## Settled

### Name: Varanus Linux
Package and project prefix: `varanus` (e.g. `varanus-settings`, `home:<user>:Varanus`).

### License: MIT (2026-12-03)
Chosen for maximum reuse, including by openSUSE, and to match openSUSE's spec-file
fallback convention. Per-file SPDX exceptions: kernel patches/config are
`GPL-2.0-only`, artwork is `CC-BY-SA-4.0`. The name and logo are reserved in
`TRADEMARKS.md`, and forks must rebrand. GPL-3.0-or-later was the alternative considered.

### CPU target: x86-64-v3 first; v4 and znver4 later
- Name the OBS repository `x86_64_v3` from the start. Scope flags in prjconf with
  `%if "%_repository" == "x86_64_v3"` so that adding `x86_64_v4` / `znver4` later
  only means adding repositories, with no restructuring.
- The `i586` arch in the same repo keeps baseline flags, since the 32-bit gaming
  libraries can't use v3.
- v3 means Intel Haswell (2013) and newer, and AMD Excavator/Zen and newer. The ISO
  and the add-on repo must check the CPU before installing and refuse on non-v3 CPUs.
  The check: `/lib64/ld-linux-x86-64.so.2 --help` lists the supported glibc-hwcaps levels.
- When v4/znver4 arrive, add CachyOS-style automatic repo selection by CPU.

### CPU-target flags: defined once in `:Core`'s prjconf, inherited by path (2026-12-03)
`obs/core.prjconf` holds the `Optflags` for each CPU-target repository, guarded only by
`%if "%_repository" == "<target>"` and deliberately not by `%_is_this_project`. Other
subprojects (`:Gaming`, `:Optimized`, ...) inherit the flags by listing
`home:johnny_swingdice:Varanus:Core` with the same repository name in their repository
`<path>`. Their own prjconfs hold only project-specific settings.
Reason: one place to change compiler flags per target, so adding v4/znver4 means one prjconf edit.
Alternatives considered: copy the Optflags block into every subproject's prjconf
(drifts); guard with `%_is_this_project` (stops the inheritance this relies on).

### CPU check: RPM arch `x86_64_v3` (hard gate) + a marker for a readable error, `varanus-cpu-check` kept (2026-12-08)
The add-on repo half of "CPU target". Three parts:
1. **Hard gate.** Every package with code compiled for x86-64-v3 (non-noarch, x86_64, in an
   `x86_64_v3` repository) is built as RPM arch `x86_64_v3`: build target
   `x86_64_v3-linux`, `post-build-checks` left out of the build root (it deletes or rejects
   `x86_64_v3` RPMs), and the build constrained to workers with `x86-64-v3`. libzypp hides
   such packages on CPUs below v3, so they can't be installed there. i586 builds stay
   baseline. These settings live once in `obs/core.prjconf`; `:Gaming` and `:Kernel`
   inherit them through the repository path (verified on OBS 2026-12-08).
   **Exception: kernel-cachyos** is built as RPM arch `x86_64`. `obs/kernel.prjconf` sets
   `Target: x86_64-linux`. Under the v3 target, Tumbleweed's `pesign-obs-integration`
   (10.2+git20261118) signs vmlinuz without a PE signature: `pesign-repackage.spec.in`
   tests a bare `%ifarch x86_64`, so it takes the appended-signature branch. Its inner
   `rpmbuild` has no `--target`, so the repackaged RPMs come out `x86_64` anyway. The
   kernel still compiles for x86-64-v3 (its own config), keeps
   `Requires(pre): varanus-cpu-check`, and meta packages pull it with
   `Requires: (kernel-cachyos if varanus-needs-x86-64-v3-cpu)`. Lost: zypper doesn't hide
   it on older CPUs when installed by name; the `%pretrans` gate refuses it there instead.
2. **Readable error.** A tiny package `varanus-needs-x86-64-v3-cpu`, built as arch
   `x86_64_v3`, explains the requirement. Noarch meta packages (`varanus-gaming`,
   `varanus-base`, ...) `Requires: varanus-needs-x86-64-v3-cpu` and pull each v3 package
   with `Requires: (<pkg> if varanus-needs-x86-64-v3-cpu)`. On a CPU below v3 zypper then
   says `nothing provides 'varanus-needs-x86-64-v3-cpu' needed by varanus-gaming`; with
   plain `Requires` it would name the v3 package instead (zypper reports one per package).
3. **Backstop.** `varanus-cpu-check` (noarch, Lua `%pretrans`, checks
   `ld-linux-x86-64.so.2 --help` with `GLIBC_TUNABLES` cleared; allows build roots, a
   missing loader, unrecognized output and `VARANUS_SKIP_CPU_CHECK=1`) stays, and v3
   packages keep `Requires(pre): varanus-cpu-check` on x86_64. It only matters when zypp's
   arch is forced (e.g. `arch =` in zypp.conf).
Reason: the `%pretrans` gate alone is soft (packages committed earlier stay;
`ZYPP_SINGLE_RPMTRANS=1` skips it); OBS builds and publishes `x86_64_v3` RPMs from an
ordinary `x86_64` repository, and the marker keeps the error readable.
Alternatives considered: the `%pretrans` gate alone (soft); arch only (error names the
v3 package or says "No provider"); a marker with plain `Requires` (zypper names the v3
package, not the marker: tested); a v3 helper package carrying the dependencies (works,
but one more package per meta package); `Requires: namespace:modalias(cpu:...)` (never
satisfied, even on a v3 CPU: tested); no gate.
Kernel alternatives considered: carry a patched `pesign-obs-integration` in our OBS
project (rejected: a fork of the Secure Boot signing tool to maintain); keep the unsigned
`x86_64_v3` kernel (rejected: doesn't boot under Secure Boot). Revisit once upstream
`pesign-obs-integration` handles `x86_64_v3` (reported: https://github.com/openSUSE/pesign-obs-integration/issues/92).
4. **Images.** kiwi-ng installs the `x86_64_v3` packages when it runs on a v3+ CPU
   without `--target-arch`: libzypp detects the arch, as on an installed system (verified
   locally 2026-12-09). The `:Images` prjconf sets `Target: x86_64-linux`, as `:Kernel`
   does: OBS evaluates `:Core`'s prjconf with `:Core`'s own `%_repository`, so its
   `Target: x86_64_v3-linux` reaches every project that paths to it, whatever the
   repository's name. Under that target obs-build runs `kiwi system crossprepare`, which
   kiwi 10 lacks: the build fails (OBS, 2026-12-09). It also sets
   `Constraint: hardware:cpu:flag x86-64-v3`: on a worker below v3, kiwi's zypper would
   hide the v3 packages.
   Alternatives considered: the inherited `x86_64_v3` target (fails on OBS:
   `KiwiCommandNotLoaded: Command "crossprepare" not found`); kiwi `--target-arch x86_64`
   (hides the v3 packages: tested).
   Verified on OBS 2026-12-09: an image built this way holds `ananicy-cpp` and the marker
   as `x86_64_v3` RPMs. Image descriptions list `zypper` in the bootstrap packages (OBS
   only provides what the description names).
Changed 2026-12-08: was "`%pretrans` gate now, RPM arch `x86_64_v3` probed later". The OBS
probe and the marker test settled it.
Changed 2026-12-08: kernel-cachyos excepted from the RPM arch `x86_64_v3` build (see 1.),
after its first v3 build on OBS (7.3.7.2-6.1) had no PE signature on vmlinuz.
Evidence: docs/research/cpu-check.md ("OBS and arch", "Readable error under the arch gate",
"On OBS", "Kernel signing under the x86_64_v3 target", "KIWI images from the `x86_64_v3`
repositories").

### Desktop: KDE Plasma first; COSMIC and others later
- Keep `varanus-settings` and `varanus-base` desktop-agnostic. Desktop specifics go
  in per-desktop packages: `varanus-desktop-kde` now, `varanus-desktop-cosmic` later.
  These hold the package list, default configs, and branding/theme.
- Build one ISO per desktop from a shared KIWI description, using KIWI profiles.
- Gaming tooling and settings must not assume KDE. For example, the first-boot helper
  should be a standalone app, not a KDE-only tool.

### Base: Tumbleweed (reaffirmed 2026-12-12)
Varanus stays an add-on to Tumbleweed and does not move to another base.
Reason: Tumbleweed is current, tested, and is the distro users actually run. Nobody else has
built a gaming distro on it yet, while Fedora has Nobara, Arch has CachyOS and Debian has PikaOS.
Alternatives considered (docs/research/base-candidates.md, 2026-12-11): Void, OpenMandriva
ROME, PCLinuxOS, AerynOS and MocaccinoOS. All were ruled out for lacking signed Secure Boot
and/or OBS support. Moving would lose OBS, Secure Boot and the work built on them, and
Tumbleweed's own v3 builds are only 122 hwcaps packages, so v3 doesn't depend on the base.
Not surveyed: Gentoo (official binhost with x86-64-v3, signed shim). Assessing it needs a
stage3 container test. Revisit only if a Tumbleweed blocker appears.

### Build infrastructure: public OBS (build.opensuse.org)
OBS builds, signs, and publishes all packages, repos, and the ISO. A few gaps get
small external helpers:
- **GitHub** hosts the source of truth (this repo). OBS builds straight from it via
  per-package scmsync (see "Source delivery" below).
- **GitHub Actions** handles scheduled polling of upstream (CachyOS `linux-cachyos`
  and `CachyOS/linux` releases), because OBS has no cron. It also runs QEMU boot tests on the ISO
  before `osc release`.

Revisit self-hosted OBS only if we want a full Tumbleweed rebuild. That is likely
beyond public OBS fair use.

### Planned OBS project layout
```
home:<user>:Varanus           container project, metadata only
  :Kernel      kernel-cachyos + kernel modules (nvidia-open, xpadneo, xone)
  :Core        varanus-settings, varanus-base, patterns, release/branding, zypp drop-in
  :Gaming      ananicy-cpp + rules, Bottles, gaming tools Tumbleweed lacks (no Proton RPM, see "Gaming package set")
  :Optimized   curated _links to openSUSE:Factory, rebuilt with v3 Optflags
  :Images      KIWI live ISO
  :Release     the single published repo users add; tested builds released here
```

### Source delivery: per-package scmsync from GitHub (2026-12-03)
Each OBS package's meta points at its directory in this repo:
`<scmsync>https://github.com/Nwyfre/Varanus-Linux?subdir=<dir>#main</scmsync>`.
OBS clones and builds it directly, so there's no `osc commit` and no duplicate sources.
- `.obs/workflows.yml` (one OBS workflow token + one GitHub webhook to
  `/trigger/workflow?id=<token-id>`) tells OBS about pushes, and later runs PR test builds
  with `branch_package`, which pins the PR's commit in the branched package's scmsync
  and reports results as GitHub commit statuses.
- Prjconf and project meta stay in `obs/` and are applied with `osc meta`, not via
  whole-project scmsync (`_config`), which the OBS guide calls more limited.
- Requires a public repo. build.opensuse.org workers have no network, so upstream sources
  come from a server-side `_service`: `obs_scm` in default mode (the OBS source server,
  which has network, clones the pinned tag after each sync), then buildtime `tar` +
  `recompress`. Nothing large goes into our git. `tools/local-build` runs the server-side
  steps itself (`tools/obs-server-services`). Changed 2026-12-04: was "git, LFS or
  manual-mode services"; manual mode would commit every tarball to git history.
  Verified 2026-12-04: ananicy-cpp and ananicy-rules-cachyos in `:Gaming` got their
  `_service:obs_scm:*.obscpio` from the source server right after the meta was applied, and built.
- Verified 2026-12-04: `trigger_services` on push re-syncs an scmsync package (a push
  to main produced a new OBS revision within seconds and it built). The per-package
  runservice webhook (`/trigger/webhook?id=`) fallback isn't needed.

Alternatives considered: whole-project scmsync with `_manifest` + `_config` (least
duplication, more limited); `osc commit` from `osc/` checkouts (duplicate source of truth).
Reason: keeps this repo the only source of truth with the least moving parts.
Exception (2026-12-05): kernel-cachyos fetches CachyOS's signed release tarball
server-side instead of using `obs_scm` (see "Kernel"). Its spec and config overlay still
live here.

### Kernel: separate `kernel-cachyos` package
It is built from CachyOS's kernel sources and config, adapted for openSUSE (SELinux,
dracut, module signing). It is not layered on SUSE's `kernel-source`. Secure Boot uses
the OBS project cert via `pesign-obs-integration`, which users enroll once through MOK.
Kernel modules (KMPs) must be built against this flavor.
- **Sources** (2026-12-05): the pre-patched, PGP-signed `CachyOS/linux` release
  tarball (`cachyos-<ver>-<rel>.tar.gz` + `.asc`), fetched server-side on OBS and verified
  against Peter Jung (E8B9AA39F054E30E8290D492C3C4820857F654FE) and Eric Naim
  (E18447AC260021D31F3FF6C4C8A2A4774B8B63C4). This is an exception to "Source delivery":
  `obs_scm` would clone the whole kernel history. Alternative: the kernel.org tarball plus a
  patch we derive by diffing CachyOS/linux's tag against the kernel.org tag (large, unsigned,
  and ours to carry).
- **Compiler** (2026-12-05): GCC, like CachyOS's `linux-cachyos-gcc`. Clang ThinLTO
  (CachyOS's default) comes later as a measured change. Reason: same toolchain as
  Tumbleweed's kernel and SUSE's KMP macros, shorter OBS builds, and fewer unknowns
  while booting, signing and KMPs are proven. Alternative: ThinLTO from the start
  (KMPs then need `LLVM=1`, and OBS builds get heavier).
- Changed 2026-12-05: was "upstream sources plus the CachyOS patchset". CachyOS no
  longer publishes a base patch (`kernel-patches/7.3` has only `misc/` and `sched/`); the
  patchset now ships only inside the `CachyOS/linux` tree. Evidence:
  docs/research/kernel-cachyos.md.

### kernel-cachyos MOK certificate in `/etc/uefi/certs` (2026-12-05)
`kernel-cachyos` installs the OBS project certificate as `/etc/uefi/certs/<id>.crt` (DER,
`<id>` = first 8 hex digits of its SHA1 fingerprint), an exception to "vendor files under
`/usr`", marked `# varanus-check: allow-etc` in the spec.
Reason: suse-kernel-rpm-scriptlets (`cert-pre`/`cert-post`/`cert-posttrans`) hardcode that
path for `mokutil --import`; kernel-default does the same, so both kernels share one
enrollment flow.
Alternatives considered: ship it under `/usr/share` and enroll it with our own scriptlet
(duplicates SUSE's MOK logic, and the `--certs` handling in `rpm-*` would point at a
missing file); skip MOK enrollment (Secure Boot users would enroll the cert by hand).

### kernel-cachyos lockdown: integrity under Secure Boot only, as Tumbleweed (2026-12-06)
`kernel-cachyos` carries SUSE's lockdown-in-Secure-Boot patch from `kernel-source`
(`LOCK_DOWN_IN_EFI_SECURE_BOOT`), so the kernel enters `integrity` lockdown when booted
with Secure Boot on, and none otherwise.
Reason: Secure Boot users get what kernel-default gives them (no unsigned modules,
`/dev/mem` or kexec of unsigned kernels), while users with Secure Boot off keep MSR
writes (undervolting) and hibernation; this follows "Keep Tumbleweed's safety defaults".
Alternatives considered: `LOCK_DOWN_KERNEL_FORCE_INTEGRITY` (always on, so it blocks
undervolting and hibernation even without Secure Boot); no lockdown (CachyOS's behavior,
which leaves Secure Boot protecting only the boot itself). Evidence: kernel-cachyos ran
with lockdown `none` under Secure Boot, docs/research/kernel-cachyos.md "VM boot test".

### Patterns and recommends: Recommends off, no patterns, drift tracked by a scheduled job (2026-12-03, reaffirmed 2026-12-11)
Verified in Tumbleweed containers on 2026-12-03 and 2026-12-11
(docs/research/pattern-reinstall.md, docs/research/recommends-update.md):
- A removed package comes back on every real `zypper dup` **and** `zypper up` that
  updates any installed package recommending it, whether a pattern or a plain package.
  `zypper inr` and reinstalling the recommender do the same.
- No libzypp setting stops only that (zypper hardcodes the behavior, libzypp 17.38.17).
  `solver.onlyRequires = true` prevents it, and so do a lock on the removed package or
  removing every package that recommends it.
- `zypper rm -t pattern X` removes only the pattern package. Its contents stay installed.

GeckoLinux, the precedent, used the same approach: onlyRequires plus a hand-written
313-package image list. That list was frozen at install time, its pattern packages stayed
installed, and it set `solver.cleandepsOnRemove` (docs/research/geckolinux.md). It had no
technique that avoids the gaps. Its users hit missing packages (issue #142) and painful
upgrades (#553).

Reason (2026-12-11): onlyRequires is the only way a user's removal sticks. The cost is
tracking what Tumbleweed delivers only through Recommends, so we automate that tracking
instead of finding gaps one VM run at a time.

Alternatives considered (2026-12-11):
- Recommends on, plus a zypp commit plugin that locks what the user removes. No list to
  maintain, but a larger install. A lock on something later *required* stops `zypper dup`
  with a conflict the user has to resolve. The plugin would also have to tell user
  removals apart from dup's own removals. Rejected.
- Keep `patterns-base-minimal_base`/`-base` installed, as GeckoLinux did, so their Requires
  track Tumbleweed. Rejected for now, since it conflicts with "no patterns". The drift
  job covers the same changes.
- Recommends on, plus libsolv's `disfavor`/`excludefromweak` for removed packages
  (2026-12-11, docs/research/disfavor.md). In libsolv it is the ideal: removals stick,
  new Recommends still arrive, required packages still install. libzypp doesn't expose
  either job, so it needs an upstream libzypp feature (zypper#240). Revisit if it lands.
- dnf5 as the package manager users work with (rejected 2026-12-12, docs/research/dnf-weak.md,
  docs/research/tw-dnf5.md). Tumbleweed ships dnf5 and it works there. After an onlyRequires
  install, its `exclude_from_weak_autodetect` keeps skipped and removed Recommends out, while
  new Recommends still arrive. Costs: zypper can't be removed, so both would coexist with two
  repo configs; zypp commit plugins (snapper, permissions, reboot check, btrfs defrag) don't run
  on dnf5 transactions; two kernel pruners would need reconciling; and Agama installs with
  libzypp anyway. The drift triage it would save is expected to be small, since most of the
  237 first-audit packages are probably skips.
- `solver.cleandepsOnRemove = true` (GeckoLinux). Untested. With many packages marked
  auto-installed (docs/research/unpattern.md) it could remove more than the user expects.

Decisions:
- The installed system has **no patterns**. The ISO installs explicit package lists.
  Changed 2026-12-10, two exceptions (docs/research/installer.md):
  `patterns-glibc-hwcaps-x86_64_v3` stays. zypp adds it on any x86-64-v3 CPU even with
  onlyRequires (hardware Supplements), and its only job is to bring in the v3 glibc
  libraries. The installer selects the `selinux` pattern so Agama writes `security=selinux`,
  then removes the pattern packages (see "Installer").
- `varanus-settings` ships `/usr/etc/zypp/zypp.conf.d/50-varanus.conf` with
  `solver.onlyRequires = true`. Users override it in `/etc/zypp/zypp.conf.d/`.
  Tumbleweed's `zypp-no-recommends` (microos-tools) ships the same setting as
  `no-recommends.conf`. We keep our own file so the setting stays under our name and control.
- `varanus-base` hard-requires the essentials. We track Tumbleweed transitions
  ourselves, since patterns no longer deliver them.
- Added 2026-12-12: `varanus-base` requires each Tumbleweed `-x86-64-v3` hwcaps library
  conditionally, as `(libfoo-x86-64-v3 if libfoo)`. Tumbleweed delivers them only through
  Supplements of `<lib> = <version> & patterns-glibc-hwcaps-x86_64_v3`. Plain Supplements
  don't apply under onlyRequires (only hardware ones do), so a Varanus install gets none of
  them (docs/research/recommends-drift.md). The drift job reports new ones.
- Added 2026-12-11: a scheduled "Recommends drift" GitHub Action, built like "KMP sync". From
  Tumbleweed repo metadata, it compares what a stock Tumbleweed KDE install gets through
  Recommends with the Varanus install set (our metas' Requires plus the installer's package
  list). It reports packages that are new, renamed or dropped against a reviewed baseline
  kept in the repo. Each one gets a deliberate decision: Requires, or skip with a reason.
  The first run is the one-time full audit. Built 2026-12-11: `tools/recommends-drift`,
  baseline `docs/recommends-baseline.txt`, workflow `recommends-drift.yml` keeps one
  "Recommends drift" issue (docs/research/recommends-drift.md).
- Audit the Recommends of gaming packages and promote what they truly need
  (e.g. 32-bit Vulkan) to Requires.
- Provide a one-time "unpattern" helper for existing Tumbleweed users (see "Unpattern helper").
- No PackageKit. Discover uses the Flatpak backend only.

### Codecs and NVIDIA: first-boot opt-in
Public OBS forbids patent-encumbered and non-redistributable software, so the ISO
can't bundle them. A first-boot helper adds Packman and NVIDIA's repo.

### Browser: Brave preinstalled from Brave's RPM repo; others offered at first boot (2026-12-12)
- Brave (`brave-browser`) is preinstalled from Brave's own repo
  (`https://brave-browser-rpm-release.s3.brave.com/x86_64/`, key `brave-core.asc`), the
  install method Brave documents for openSUSE. Tumbleweed doesn't ship it (checked
  2026-12-12). We ship only the repo definition and key, never Brave's binaries, so
  nothing non-redistributable is built or hosted on OBS. Whether the image profile or a
  `varanus-repos` package carries the repo is the same open question as for our own repos
  (roadmap Phase 5).
- The first-boot helper offers Chrome, Chromium, Firefox and Vivaldi. Chromium and Firefox
  come from Tumbleweed; Chrome and Vivaldi need their vendors' repos, added only when chosen.
- Unlike Packman and NVIDIA ("Codecs and NVIDIA"), this third-party repo is on by default.
  Reason: the user's choice of default browser (2026-12-12).
- Reported by users, unverified: profile-lock errors (a stale
  `~/.config/BraveSoftware/Brave-Browser/SingletonLock`) and crashes tied to the GPU shader
  cache on Tumbleweed (workaround `--disable-gpu-shader-disk-cache`). Test before shipping.
Alternatives considered: Firefox from Tumbleweed (stock KDE's default); Brave from Flathub;
LibreWolf (not for now: no Tumbleweed package, Firefox-sized to rebuild on OBS).

### Keep Tumbleweed's safety defaults
SELinux, firewalld, Btrfs + snapper, and CPU mitigations stay on. Add zstd Btrfs
compression. Skip TLP, which conflicts with power-profiles-daemon.

### Split-lock slowdown off: `kernel.split_lock_mitigate = 0` (2026-12-03)
`varanus-settings` sets it to 0. The kernel default (1) deliberately slows a process that
performs split locks so it can't degrade other processes. Some Windows games under Proton
trigger this and stutter badly. With 0 the kernel still logs a warning. This is
performance isolation between local processes, not a data-leak mitigation, and it is not
part of `mitigations=`, so the "keep CPU mitigations" rule above still holds.
Reason: removes game stutter at the cost of local-only performance isolation; CachyOS ships the same.
Alternatives considered: keep the kernel default; defer until benchmarked.

### sched-ext: Tumbleweed's `scx.service` with `scx_flash`, enabled by preset (2026-12-04)
`varanus-base` requires Tumbleweed's `scx` package. `varanus-settings` ships a systemd
preset that enables `scx.service`, which Tumbleweed leaves disabled. The scheduler is
`scx`'s own default in `/etc/default/scx` (`scx_flash`). Users change it there or with
`scxcli`/`scxtui`, or disable the service to return to the kernel's own scheduler
(BORE on kernel-cachyos, EEVDF on kernel-default). We don't rebuild `scx`.
Reason: no package to maintain, and it doesn't fight the scx-owned `/etc/default/scx`.
`scx_flash` targets low-latency desktop use. Findings: `docs/research/sched-ext.md`.
Alternatives considered: `scx_loader` (unauthenticated system D-Bus service flagged by
the SUSE Security Team in Nov 2025; Tumbleweed doesn't ship it); `scx_lavd` default
(needs a patched `scx` `_link` in `:Gaming`, or an `SCX_SCHEDULER_OVERRIDE` drop-in that
silently overrides `/etc/default/scx`). Revisit `scx_lavd` once we can benchmark.

### ananicy-cpp rules in `/etc/ananicy.d` as `%config(noreplace)` (2026-12-04)
`ananicy-rules-cachyos` installs into `/etc/ananicy.d`, an exception to "vendor files
under `/usr`". ananicy-cpp 1.2.0 reads only that directory (hardcoded; one env var swaps
it for another single directory, with no `/usr` + `/etc` merging). Edited files survive
updates, and the new version lands as `.rpmnew`. Specs mark such exceptions with
`# varanus-check: allow-etc <reason>`.
Reason: upstream docs and admin edits work as expected; same as Arch and CachyOS.
Alternatives considered: `/usr/share/ananicy.d` + `ANANICY_CPP_CONFDIR` drop-in (edits in
`/etc/ananicy.d` would silently do nothing); patch ananicy-cpp for `/usr` + `/etc` merging
(cleanest, but a C++ patch to carry until upstream takes it).

### Gaming meta-package: `varanus-gaming` in `:Gaming` (2026-12-04)
`varanus-gaming` (noarch, `gaming/`) requires the packages we build in `:Gaming`
(ananicy-cpp, ananicy-rules-cachyos, Bottles) plus `varanus-base`. Changed 2026-12-05: it
also requires the gaming apps that come from Tumbleweed (see "Gaming package set").
`varanus-base` in `:Core` keeps the essentials that come from Tumbleweed and never
requires a `:Gaming` package. Services from `:Gaming` are still enabled by
`varanus-settings`' `80-varanus.preset` plus a `%triggerin` per package (as for scx),
since rpm may install the service before the preset file.
Reason: `:Core` stays buildable and installable without `:Gaming`, matching the OBS layout.
Alternatives considered: `varanus-base` requires ananicy-cpp (`:Core` would depend on
`:Gaming` at install time); move ananicy into `:Core` (changes the layout); ISO package
list only (nothing pulls it back if removed, no pointer for existing Tumbleweed users).

### Gaming package set: Tumbleweed first, Bottles ours, no Proton RPM (2026-12-05)
Audited against Tumbleweed on 2026-12-05. `varanus-gaming` requires the gaming apps
Tumbleweed already ships (Steam, Lutris, wine-staging, …) as well as what we build;
`varanus-base` stays essentials-only. Steam and wine-mono come from Tumbleweed's Non-OSS
repo, so Varanus images enable it.
- **Proton:** no Proton RPM. Steam's own Proton covers the default case, and
  `varanus-gaming` requires Tumbleweed's ProtonPlus so users can add GE-Proton or
  proton-cachyos themselves.
- **Swaps:** ProtonPlus replaces ProtonUp-Qt, and LACT replaces CoreCtrl. Both are current
  in Tumbleweed, so there is nothing to package.
- **Outdated tools:** use Tumbleweed's gamescope (3.16.31; upstream 3.17.1) and
  protontricks (1.15.0; upstream 1.15.2). Revisit when the gap matters.
- **Bottles:** not in Tumbleweed. We carry our own copy in `bottles/`, imported from
  `games:tools/Bottles` (every dependency is in Tumbleweed), and deliver it to `:Gaming`
  via scmsync like our other packages.
- **Controller rules** (added 2026-12-05): `varanus-gaming` requires Tumbleweed's
  steam-devices (it only Supplements steam, which onlyRequires ignores) and our
  `game-devices-udev/`, which covers 21 more devices. Our copy drops upstream's Stadia
  firmware-flashing rules, which give the session user every NXP and ARM mbed USB device.
  The Stadia controller rules stay. Alternatives: steam-devices alone; gdu with
  `-Dgoogle=false` (would also drop the Stadia controller). See
  docs/research/game-devices-udev.md.
Reason: least packaging work for a small team, and nothing on public OBS that may bundle
patent-encumbered codecs.
Alternatives considered: build Proton from source (needs Valve's Steam Runtime SDK
container, impractical on OBS); repackage GE-Proton/proton-cachyos release binaries (they
may bundle gstreamer/ffmpeg codecs; unverified); package ProtonUp-Qt and CoreCtrl; carry
newer gamescope/protontricks in `:Gaming`; Bottles from Flathub only, via an OBS `_link`
to games:tools (not in git, lags upstream), or as an `_aggregate` of games:tools binaries
(binaries we didn't build or review).

### kernel-cachyos scheduler: BORE, as linux-cachyos-bore (2026-12-07)
`kernel-cachyos` adds CachyOS's BORE patch (`kernel-patches/<major>/sched/0001-bore-cachy.patch`,
as `0008-sched-bore-cachy.patch`) and sets `SCHED_BORE=y`. The rest matches
linux-cachyos-bore, whose config is identical to linux-cachyos's. `kernel.sched_bore=0`
turns BORE off at runtime.
Reason: BORE favors short-burst interactive tasks (games, compositor) over background load,
and it is the fair-class scheduler whenever sched-ext isn't running (early boot, `scx.service`
stopped or failed, see "sched-ext").
Bumps: the patch isn't in the `CachyOS/linux` tarball, so the bump Action must also fetch it
and verify it against linux-cachyos-bore's `b2sums` (`.SRCINFO`), still mechanical.
Alternatives considered: EEVDF (linux-cachyos's default; one patch less to carry).
Evidence: docs/research/kernel-cachyos.md "Spec findings".

### kernel-cachyos MOK enrollment: the installer, plus a helper for later (2026-12-07)
The installer queues the OBS cert with `mokutil --import` while the user is present,
using the password they just set, and explains the MokManager screen they will see on the
next boot. After install, a `varanus-secureboot` helper (run with sudo) asks for a
one-time password and queues the cert. A login notification, from a systemd user unit
sending a freedesktop notification (desktop-agnostic), tells the user to run it when
Secure Boot is on and the cert isn't enrolled. A root service checks at boot (before login)
and from an RPM file trigger when certs change, reading the root-only
`/sys/firmware/efi/mok-variables`, and sets a flag in `/run` that the user unit watches
(2026-12-07, `varanus-secureboot` in `:Core`, required by `varanus-base`;
docs/research/secureboot.md). SUSE's `cert-script` stays as it is: when
root has a password, `--root-pw` still enrolls the cert, as for kernel-default.
Reason: SUSE's `--root-pw` enrollment fails silently when root is locked (common with
sudo-only setups), and the cert must be enrolled again when it is renewed (the OBS project
cert expires 2029-02-10) and on systems not installed with our installer; this covers all three.
The installer half is the Agama post script (see "Installer"; verified in a VM with
Secure Boot on, 2026-12-10).
Alternatives considered: require a root password (installer sets one; breaks silently if
root is locked later, and at cert renewal); our own scriptlet that queues the cert with the
first `wheel` user's password hash via `--hash-file` (automatic, but ambiguous with several
admins, overrides SUSE's scriptlet, and MokManager support for Tumbleweed's hash format is
unverified). Evidence: docs/research/kernel-cachyos.md "VM boot test".

### Default boot kernel: kernel-cachyos, then the user's last pick, kernel-default until the cert is enrolled (2026-12-07)
kernel-cachyos is the initial default. When the user boots a different kernel from the boot
menu, that kernel's flavor becomes the default until they pick another. The default
entry is always the newest kernel of the preferred flavor. Safety net: while Secure Boot is
on and the kernel-cachyos cert isn't enrolled, the default is the newest kernel-default
instead, without changing the preference, and kernel-cachyos returns once the cert is enrolled.
A root unit in `varanus-secureboot` (it already knows the cert state) applies this at boot and
after kernel installs and removals, with `update-bootloader --default` (pbl: `grub2-set-default`
for GRUB, sdbootutil for grub2-bls and systemd-boot). It detects a manual pick by comparing the
running kernel with the entry it last set as default. Needs `GRUB_DEFAULT=saved`, which the
Varanus image sets (stock Tumbleweed has `0`, where `grub2-set-default` has no effect).
On GRUB the unit passes the id path (`<submenu id>><entry id>`, read from `grub.cfg`; the entry id
alone in the flat menu, see "GRUB menu"), not the
title path: grub2-check-default knows only titles and rewrites a stale saved title to the newest
kernel of any flavor, but leaves id paths alone; titles also carry the distro name. The unit
is started from `%transfiletriggerin`/`%transfiletriggerpostun` on `/usr/lib/modules`, which run
after the kernel's own `grub.cfg` refresh and after `%posttrans`.
Reason: Tumbleweed's default is whichever kernel sorts highest by version, so it flips to
kernel-default whenever kernel-default's version is higher, and an unenrolled kernel-cachyos
under Secure Boot stops at "bad shim loader signature", then a GRUB menu with no countdown.
Known gap: a MOK list wiped by firmware isn't noticed until the user boots kernel-default by
hand once.
Alternatives considered: GRUB `fallback` (takes only top-level entry numbers, and kernel-default
sits in the Advanced submenu; it needs a generated top-level entry at a computed index, classic
GRUB only); fallback plus steering; GRUB's `GRUB_SAVEDEFAULT` (saves a versioned entry, so
updates would never become the default); keep Tumbleweed's version sort.
Verified 2026-12-07: `update-bootloader --default` with `GRUB_DEFAULT=saved` (VM, id and
title paths) and the trigger order (container, zypper).
Snapshot boots (2026-12-08): the unit does nothing when `/` isn't the btrfs default
subvolume (a read-only snapshot booted from GRUB's snapshot menu runs whatever kernel that
snapshot's frozen grubenv names), and a kernel booted after the root subvolume changed
(`snapper rollback`) isn't a pick: the default is set again from the preference.
systemd-boot and grub2-bls (2026-12-08, `varanus-secureboot` 0.3.0): the same rules, with
the entries and the default read through sdbootutil; Tumbleweed sets the newest kernel there
too (`sdbootutil set-default-snapshot`). Secure Boot verified there too (2026-12-08): an
unenrolled kernel-cachyos fails on both, and grub2-bls then waits for a key, as classic GRUB
does. Evidence: docs/research/boot-default.md.

### GRUB menu: flat list, recovery entries kept (2026-12-07)
The Varanus image sets `GRUB_DISABLE_SUBMENU=y` next to `GRUB_DEFAULT=saved` in
`/etc/default/grub`: every kernel (both flavors, every installed version) is a top-level
entry followed by its recovery entry, and GRUB highlights the saved kernel. `varanus-secureboot`
0.2.1 saves the entry id in this layout, and still the id path in Tumbleweed's submenu layout
(systems not installed from the image). Tumbleweed's grub2 reads only `/etc/default/grub` (no
drop-in directory), so this is an image setting, not a package one.
Reason: with a saved submenu path GRUB highlights "Advanced options", not the kernel; a flat
list shows the flavor choice from "Default boot kernel" directly and takes one keypress to switch.
Recovery entries stay as a failsafe (stock: `single`, without `GRUB_CMDLINE_LINUX_DEFAULT`).
Alternatives considered: flat with `GRUB_DISABLE_RECOVERY=true` (shortest menu, loses the
failsafe); keep Tumbleweed's submenu (no change, misleading highlight).
Verified 2026-12-07: `tests/boot-default/vm-unit-test.sh` with `LAYOUT=flat` and
`LAYOUT=submenu` (VM, Secure Boot on), 0 failures each; the flat menu screenshot highlights
the saved kernel. Evidence: docs/research/boot-default.md "Flat menu".

### Firmware: varanus-base Requires the desktop firmware set and CPU microcode (2026-12-07)
`varanus-base` (0.4.0) Requires every `kernel-firmware-*` subpackage except
server/datacenter NIC firmware (bnx2, chelsio, dpaa2, liquidio, mellanox, nfp, prestera,
qlogic), plus `sof-firmware`, `ucode-amd` and `ucode-intel`. That is about 690 MiB installed.
The image, installs and Tumbleweed systems moved to Varanus all get the same set. When Tumbleweed
adds or renames a subpackage, the list is updated; `tests/varanus-base/install-test.sh` fails
on any subpackage that is neither required nor excluded.
Reason: with onlyRequires, a kernel install brings CPU microcode but no device firmware (the
kernel only Recommends `kernel-firmware`, and the subpackages' hardware Supplements fire only
on `zypper inr`), so amdgpu, Intel/NVIDIA GPUs, Wi-Fi and Bluetooth have none. Requiring
the set also covers a GPU or Wi-Fi card swapped in after install.
Alternatives considered: everything, like stock Tumbleweed (`kernel-firmware-all`, about
940 MiB with SOF and microcode; no list to keep); hardware-matched only (the image ships all,
installed systems keep matched firmware via a `zypper inr` unit; smallest, but swapped-in
hardware has none until it runs).
Verified 2026-12-07: container experiment, docs/research/firmware.md.

### GPU drivers: varanus-base Requires the Vulkan and VA-API drivers, NVK included (2026-12-09)
`varanus-base` (0.5.0) Requires `libvulkan_radeon`, `libvulkan_intel`, `libvulkan_nouveau`
(NVK), `Mesa-vulkan-anti-lag`, `Mesa-libva` and `intel-media-driver`, about 121 MiB installed.
`varanus-gaming` (0.4.0) adds `libvulkan_nouveau-32bit` and `Mesa-vulkan-anti-lag-32bit`;
steam and wine-staging-32bit already pull the 32-bit radeon and intel drivers once the
64-bit ones are installed.
Reason: with onlyRequires, the hardware Vulkan driver arrives only in the transaction that
installs kernel-default on matching hardware, and the VA-API drivers never do. A KIWI image
or a swapped-in GPU would get lavapipe (CPU Vulkan) only.
Alternatives considered: Vulkan only, VA-API later (no hardware video decode/encode for
Remote Play or browsers); radeon and intel only, like stock Tumbleweed (NVIDIA users without
the proprietary driver would get lavapipe); an image-only package list (systems moved from
Tumbleweed and swapped-in GPUs stay without).
Verified 2026-12-09: container experiment, docs/research/gpu-drivers.md. The rest of the
gaming Recommends audit: docs/research/gaming-recommends.md.

### Unpattern helper: `varanus-unpattern` package, flags cleared in `AutoInstalled` (2026-12-09)
A noarch package in `:Core` ships the `varanus-unpattern` command. Existing Tumbleweed users
run it once with sudo. It shows the plan by default and acts only with `--apply`. It Requires
`varanus-settings`, so `solver.onlyRequires` is in effect. `varanus-base` doesn't require it,
because fresh Varanus installs have no patterns.
With `--apply` it:
1. Removes every installed `patterns-*` package except Varanus's own (`patterns-varanus*`)
   and, since 0.2.0 (2026-12-10), the glibc hwcaps trigger (`patterns-glibc-hwcaps-*`, see
   "Patterns and recommends").
   It runs a dry run first and stops, listing the packages, if anything else would go.
2. Takes the packages that became `zypper packages --unneeded` (comparing the lists from
   before and after) out of `/var/lib/zypp/AutoInstalled`, so they count as user-installed.
   It repeats this until the list matches the one from before, because clearing flags can
   make more packages unneeded. It keeps a backup and refuses while zypper holds its lock.

Reason: removing a pattern leaves its contents installed but marks them unneeded, base tools
included, so `zypper packages --unneeded` or YaST would offer to remove most of the system.
Verified 2026-12-09: docs/research/unpattern.md.
Alternatives considered: `zypper in -f` to clear the flag (supported, but reinstalls every
affected package, likely 1000+ on a KDE desktop); ship the command in `varanus-settings` (it
would sit unused on every fresh install); a script in the repo only (no package, nothing
updates it).

### Writeback: lower dirty ratios, caps for slow disks, as CachyOS (2026-12-09)
`varanus-settings` 0.6.0 sets `vm.dirty_ratio = 10` and `vm.dirty_background_ratio = 3`
(kernel defaults 20 and 10). `61-varanus-writeback.rules` caps each slow disk's dirty data
with `bdi/strict_limit` and `bdi/max_bytes`: 16 MiB for USB disks, and 256 MiB for other
removable disks, HDDs and SD/eMMC. Internal SSDs and NVMe are not capped.
The values come from CachyOS-Settings (2026-11-09); the files are our own (theirs are GPL-3.0).
Reason: with the defaults a 32 GB machine buffers about 6 GB, so copies to a USB stick
"finish" early and unmount or suspend then stall for minutes.
Alternatives considered: only the per-disk caps (no change for internal drives); keep the
kernel defaults; fixed `dirty_bytes` values (don't scale with RAM; CachyOS used them
before November 2026).
Verified 2026-12-09: VM test, docs/research/writeback.md.

### kernel-cachyos bumps: daily Action, push within a series, PR across series (2026-12-09)
`.github/workflows/kernel-bump.yml` runs `tools/kernel-bump` daily. It follows the newest
`linux-cachyos-bore` commit in CachyOS/linux-cachyos: the `CachyOS/linux` tag (asset digests
from the release API), `config` and the BORE patch, both checked against `.SRCINFO`'s b2sums.
The BORE patch is pinned to the newest `kernel-patches` commit with a matching b2sum.
`tests/kernel-cachyos/prep-check.sh` then runs `%prep` in a Tumbleweed container.
- Same series (7.3.x), check passed, `PKGBUILD` unchanged apart from versions and checksums:
  commit to main, so OBS builds it right away.
- New series, failed check, a new upstream source, or other `PKGBUILD` changes (its
  `prepare()` may need mirroring): a pull request for review.

Reason: the user wants fully automatic bumps wherever they are tested and proven. Within a
series, `%prep` covers what usually breaks (patch context, config overlay). A new series
can break our SUSE patches at compile time, which only a full build shows. Once Phase 5
gates `:Release` on a VM boot test, new series can be pushed automatically too.
Alternatives considered: always a PR (kernel updates wait on the user); always push (a
broken new series would only show up as a failed OBS build).

### KMPs for kernel-cachyos: KMP-only copies of Factory's specs, tracking Factory's versions (2026-12-09)
Tumbleweed ships xpadneo, xone and nvidia-open-driver-G07-signed, building only
`-kmp-default` and `-kmp-longterm`. We carry our own copy of each Factory spec in git
(scmsync to `:Kernel`), changed to build only `<name>-kmp-cachyos`:
`BuildRequires: kernel-cachyos-devel`, `%kernel_module_package cachyos`, no `%files` for
the main package, and `# needssslcertforbuild` so the modules are signed with the project
cert that kernel-cachyos trusts (Factory's xone spec doesn't sign).
- **Userspace stays Tumbleweed's:** xpadneo, xone and xone-dongle-firmware from Tumbleweed;
  NVIDIA userspace from NVIDIA's repo (first-boot opt-in, "Codecs and NVIDIA"). None of our
  package names overlap Tumbleweed's. The open GPU kernel modules are MIT/GPL-2.0 and in
  Tumbleweed's OSS repo, so building them on public OBS is fine.
- **Versions track Factory exactly:** the userspace packages require `<name>-kmp = <version>`,
  which our KMP provides only while the versions match. A lagging KMP would make zypper pick
  `-kmp-default` instead. A daily Action syncs Version, sources and patches from Factory.
  Refined 2026-12-10: it syncs to the newest Factory revision whose userspace is already
  published (Tumbleweed's xpadneo/xone, NVIDIA's nvidia-common-G07), since our KMPs also
  require the userspace at their version; Factory leads Tumbleweed by days. Version-only
  syncs go to main; spec or modified-file changes come as a pull request
  (`.github/workflows/kmp-sync.yml`, `tools/kmp-sync`).
- **Sources:** the same upstream tarball as Factory, through `#!RemoteAsset` with its
  sha256 (as kernel-cachyos), so a sync is a version and digest change. A second exception
  to "Source delivery".
- **NVIDIA:** G07, non-CUDA variant only. G06 (held at 580) and the CUDA flavor are left out.
- Which package requires the KMPs: see "KMP install" (2026-12-10).

Reason: least packaging work, no vendor or repo-priority questions, and module versions that
always match the userspace Tumbleweed and NVIDIA ship.
Alternatives considered: full copies that also build the userspace packages (overlap
Tumbleweed's names, and Varanus has no vendor or priority policy); an OBS `_link` to
openSUSE:Factory (not in git, and the flavor change needs a patch anyway); G06 as well;
the CUDA variant.

### KMP install: varanus-gaming requires the controller KMPs if kernel-cachyos; NVIDIA via a `varanus-nvidia` meta (2026-12-10)
- **xpadneo, xone:** `varanus-gaming` gets `Requires: (xpadneo-kmp-cachyos if kernel-cachyos)`
  and the same for xone. The KMPs pull their userspace at the same version. Tested
  2026-12-10 (docs/research/kmp.md): the KMPs come along whichever of kernel-cachyos and the
  meta is installed first, and nothing is pulled without kernel-cachyos. A plain require
  on the userspace isn't enough: Tumbleweed's xpadneo requires an unversioned `xpadneo-kmp`,
  which `-kmp-default` (and so kernel-default) can satisfy.
- **NVIDIA:** a new noarch `varanus-nvidia` meta in `:Kernel` requires `nvidia-video-G07`,
  `nvidia-compute-G07` (NVENC, NVDEC, CUDA), `nvidia-compute-utils-G07` (nvidia-smi),
  `nvidia-open-driver-G07-signed-kmp-meta` (all from NVIDIA's repo), `switcheroo-control`
  (hybrid-GPU laptops) and `(nvidia-open-driver-G07-signed-kmp-cachyos if kernel-cachyos)`.
  The compute packages and switcheroo-control were added on 2026-12-10, once the install
  test showed nothing else pulls them with Recommends off (docs/research/kmp.md). The first-boot helper
  ("Codecs and NVIDIA") adds NVIDIA's repo and installs it; users can also install it by hand.
  On stock Tumbleweed the -kmp-meta's own require picks `-kmp-default` instead.
- kernel-default, the fallback while the cert isn't enrolled, gets none of these KMPs: wired
  pads use the in-kernel xpad driver, and NVIDIA GPUs use nouveau/NVK (varanus-base).
- Open: the window after NVIDIA's repo publishes a new version and before our KMP syncs
  (up to a day plus the OBS build), when `nvidia-common-G07` requires a KMP version we don't
  have yet.
Reason: Varanus systems get the drivers by default, without forcing kernel-cachyos on
Tumbleweed users who install `varanus-gaming` through `patterns-varanus`, and NVIDIA's list
lives in a package that is versioned in git and install-testable.
Alternatives considered: plain Requires in varanus-gaming (forces kernel-cachyos on pattern
users); varanus-base (`:Core` would depend on `:Kernel`); the first-boot helper's own NVIDIA
package list (only the helper path tested, list outside packaging).

### Installer: stock Agama with a Varanus product file, image profile and post script (2026-12-10)
The ISO runs the unmodified Agama installer and adds three files of ours:
- A product file in `/usr/share/agama/products.d/`: `mandatory_patterns: [selinux]` and no
  other patterns, an explicit `mandatory_packages` list (varanus-base, the kernels,
  NetworkManager, openSUSE-repos-Tumbleweed, ...), classic GRUB, Tumbleweed's btrfs
  snapshot layout.
- An image profile Agama loads before the user arrives: `software.onlyRequired`, the
  Varanus repos with the OBS signing key fingerprint, `/` with `compress=zstd:1` (Agama
  ignores a product's `mount_options`), the post script.
- A post script: adds the first user to `gamemode` and `lact`, queues the kernel-cachyos
  MOK cert with the password the user just set (`agama config show` has it), and removes
  the selinux pattern packages.
Prototypes: `tests/installer/varanus-product.yaml`, `varanus-post.sh` and the profile in
`agama-vm-test.sh`. Packaging them into the KIWI ISO is a Phase 5 task.
Agama turns SELinux on only when the `selinux` pattern is selected, so the product selects
it and the post script removes the two pattern packages (their contents are varanus-base
Requires). Agama doesn't copy installation repos to the target, hence
openSUSE-repos-Tumbleweed.
Reason: Agama already does what Tumbleweed's install needs (snapper root-on-snapshot,
SELinux, shim/GRUB, Secure Boot) and the VM test passes every installer requirement with
stock Agama (docs/research/installer.md, run 7, 2026-12-10).
Alternatives considered: Calamares (ships no openSUSE configuration, its zypp backend fails
on current zypper, no snapper, SELinux or MOK handling: all of it would be ours to write and
maintain); a patched Agama (a fork to maintain, with nothing it needs to change yet).

## Open
- Full rebuild vs curated list for `:Optimized`. Start curated.
- `:Optimized` flags and scope (raised 2026-12-11). CachyOS's v3 repos build with
  `-O3 -fno-plt -mpclmul`, LTO and `-z now -z pack-relative-relocs`
  (CachyOS/docker-makepkg `docker-makepkg-v3/makepkg.conf`); Tumbleweed's v3 build is
  `-O2` + LTO and only `-march` differs, which is all `obs/core.prjconf` changes today.
  Options: adopt CachyOS's flags for `:Optimized` (with a per-package `-O2` fallback).
  Scope: skip what Tumbleweed already ships as `-x86-64-v3` hwcaps libraries, and back
  each rebuild with a benchmark. Undecided.
