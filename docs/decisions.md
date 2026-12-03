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

### Desktop: KDE Plasma first; COSMIC and others later
- Keep `varanus-settings` and `varanus-base` desktop-agnostic. Desktop specifics go
  in per-desktop packages: `varanus-desktop-kde` now, `varanus-desktop-cosmic` later.
  These hold the package list, default configs, and branding/theme.
- Build one ISO per desktop from a shared KIWI description, using KIWI profiles.
- Gaming tooling and settings must not assume KDE. For example, the first-boot helper
  should be a standalone app, not a KDE-only tool.

### Build infrastructure: public OBS (build.opensuse.org)
OBS builds, signs, and publishes all packages, repos, and the ISO. A few gaps get
small external helpers:
- **GitHub** hosts the source of truth (this repo). OBS pulls from it via SCM/CI
  integration (`.obs/workflows.yml`).
- **GitHub Actions** handles scheduled polling of upstream (CachyOS `linux-cachyos`,
  kernel.org), because OBS has no cron. It also runs QEMU boot tests on the ISO
  before `osc release`.

Revisit self-hosted OBS only if we want a full Tumbleweed rebuild. That is likely
beyond public OBS fair use.

### Planned OBS project layout
```
home:<user>:Varanus           container project, metadata only
  :Kernel      kernel-cachyos + kernel modules (nvidia-open, xpadneo, xone)
  :Core        varanus-settings, varanus-base, patterns, release/branding, zypp drop-in
  :Gaming      scx, ananicy-cpp + rules, Proton build, newer tools than Tumbleweed
  :Optimized   curated _links to openSUSE:Factory, rebuilt with v3 Optflags
  :Images      KIWI live ISO
  :Release     the single published repo users add; tested builds released here
```

### Kernel: separate `kernel-cachyos` package
It is built from upstream sources plus the CachyOS patchset and config, adapted for
openSUSE (SELinux, dracut, module signing). It is not layered on SUSE's
`kernel-source`. Secure Boot uses the OBS project cert via `pesign-obs-integration`,
which users enroll once through MOK. Kernel modules (KMPs) must be built against
this flavor.

### Patterns and recommends (adopted from GeckoLinux)
Verified in a Tumbleweed container on 2026-12-03:
- A removed package comes back when the *pattern package* (or any package
  recommending it) is updated, or on `zypper inr`.
- `solver.onlyRequires = true` prevents this, and so does a package lock.
- `zypper rm -t pattern X` removes only the pattern package. Its contents stay installed.

Decisions:
- The installed system has **no patterns**. The ISO installs explicit package lists.
- `varanus-settings` ships `/usr/etc/zypp/zypp.conf.d/50-varanus.conf` with
  `solver.onlyRequires = true`. Users override it in `/etc/zypp/zypp.conf.d/`.
- `varanus-base` hard-requires the essentials. We track Tumbleweed transitions
  ourselves, since patterns no longer deliver them.
- Audit the Recommends of gaming packages and promote what they truly need
  (e.g. 32-bit Vulkan) to Requires.
- Provide a one-time "unpattern" helper for existing Tumbleweed users.
- No PackageKit. Discover uses the Flatpak backend only.

### Codecs and NVIDIA: first-boot opt-in
Public OBS forbids patent-encumbered and non-redistributable software, so the ISO
can't bundle them. A first-boot helper adds Packman and NVIDIA's repo.

### Keep Tumbleweed's safety defaults
SELinux, firewalld, Btrfs + snapper, and CPU mitigations stay on. Add zstd Btrfs
compression. Skip TLP, which conflicts with power-profiles-daemon.

## Open
- Installer: Calamares (we'd package it) or Agama.
- Full rebuild vs curated list for `:Optimized`. Start curated.
- How package sources get from GitHub to OBS (found 2026-12-03 in the OBS User Guide,
  ch. 8 + 28; summary in `.claude/skills/osc/obs-reference.md`):
  - **Per-package `<scmsync>`** in package meta (`…/Varanus-Linux?subdir=settings#main`):
    OBS builds straight from the repo. No `osc commit`, no `_link` merging.
  - **Whole-project scmsync** with `_manifest` + `_config` (prjconf in git): least
    duplication, but the guide calls project-level scmsync "even more limited".
  - **`.obs/workflows.yml`** + obs_scm `_service` (`trigger_services` on push, PR test
    builds via `branch_package`): richer CI, more token and webhook setup.
  The options combine (scmsync for sources, workflows for PR builds). Every option needs
  a public repo and a GitHub webhook (user action). Decide before the first package goes to OBS.
