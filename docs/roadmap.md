# Roadmap

Check items off as they're completed. `/handoff` updates this file at the end of each session.

## Next up
1. `:Gaming` exists on OBS and `ananicy-cpp/` + `ananicy-rules-cachyos/` are on main
   (9999d69, 2026-12-04). Apply both package metas (the guard asks the user):
   `tools/tw osc meta pkg -F obs/packages/<pkg>.meta.xml home:johnny_swingdice:Varanus:Gaming <pkg>`,
   then `tools/tw osc results home:johnny_swingdice:Varanus:Gaming`. This verifies the
   server-side `obs_scm` `_service` under scmsync (decisions.md "Source delivery"); if it
   fails, record why and fall back to committed tarballs
2. Turn ananicy-cpp on: `enable ananicy-cpp.service` in `80-varanus.preset`, and decide what
   requires it (varanus-base in `:Core` can't see `:Gaming`; maybe a gaming meta-package)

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
- [ ] Spec from upstream + CachyOS patchset/config, adapted for openSUSE (SELinux, dracut, module signing)
- [ ] `_constraints` for large build workers
- [ ] Secure Boot signing via pesign-obs-integration; MOK enrollment docs
- [ ] GitHub Action: poll linux-cachyos + kernel.org → update spec → push → OBS builds
- [ ] KMPs: nvidia-open, xpadneo, xone
- [ ] kernel-cachyos must provide `kmod(ntsync.ko)` (varanus-settings requires it when a
      kernel is installed; see `docs/research/tw-defaults.md`) and `kmod(zram.ko)`
      (zram-generator requires it)
- [ ] kernel-cachyos: keep `CONFIG_ZSWAP_DEFAULT_ON` unset, since zswap on top of zram
      compresses pages twice (`docs/research/zram.md`)

## Phase 2: Core
- [x] varanus-settings 0.1.0: zypp onlyRequires, sysctl, HDD bfq, ntsync (built with
      `osc build` against `:Core`; `tests/varanus-settings/install-test.sh` passes).
      On OBS `:Core` via scmsync, built there 2026-12-04
- [x] varanus-settings 0.2.0: zram (size = RAM, zstd, priority 100) + swappiness 100,
      page-cluster 0; local build + install test pass, built on OBS `:Core` (2026-12-04)
- [ ] varanus-settings: remaining `system-config.md` items
- [ ] Run `tests/varanus-settings/verify.sh` on a booted Varanus system
- [x] varanus-base 0.1.0: requires varanus-settings, the PipeWire audio stack and GameMode
      (incl. 32-bit libs); local build + `tests/varanus-base/install-test.sh` pass (2026-12-04).
      On OBS `:Core` via scmsync, built there 2026-12-04
- [x] sched-ext: varanus-settings 0.3.0 presets `scx.service` (scx_flash) on, with a
      `%triggerin -- scx` for install order; varanus-base 0.2.0 requires `scx`. Local
      builds + both install tests pass; built on OBS `:Core` (2026-12-04; docs/research/sched-ext.md)
- [ ] KIWI `config.sh`: enable `scx.service` explicitly (don't rely on scriptlet order)
- [ ] (optional) Report to Tumbleweed: `libgamemodeauto0-32bit` doesn't require
      `libgamemode0-32bit` (the 64-bit pair does), so 32-bit GameMode breaks without it
- [ ] x86-64-v3 CPU check (refuse on unsupported CPUs)
- [ ] "Unpattern" helper for existing Tumbleweed users
- [ ] Recommends audit for gaming packages

## Phase 3: Gaming
- [x] ananicy-cpp 1.2.0 (BPF listener, glibc 2.42 header patch from upstream) and
      ananicy-rules-cachyos 1.1.50 (`/etc/ananicy.d`, decisions.md): local builds, all 4
      upstream test suites, `tests/ananicy-cpp/install-test.sh` pass (2026-12-04)
- [ ] (optional) Report to CachyOS/ananicy-rules: 1.1.50 fails its own `lint.py` (type
      "TODO" for tumblerd, duplicate spectacle/ds.exe, 2 malformed lines); harmless at runtime
- [ ] Gaming package set; package what Tumbleweed lacks or has outdated (Proton, …)

## Phase 4: Optimized
- [ ] `:Optimized` with curated `_link`s to openSUSE:Factory; `x86_64_v3` repo pathing to
      `:Core/x86_64_v3` to inherit the v3 Optflags; i586 at baseline

## Phase 5: Images + release
- [ ] varanus-desktop-kde, branding, release package
- [ ] Installer decision (Calamares vs Agama)
- [ ] Installer/first-boot: add the first user to the `gamemode` group (GameMode's
      polkit rule and renice limit only apply to it; docs/system-config.md)
- [ ] KIWI live ISO (one description with a profile per desktop)
- [ ] First-boot helper (Packman / NVIDIA opt-in)
- [ ] QEMU boot test in GitHub Actions → `osc release` into `:Release`

## Later
- [ ] x86_64_v4 + znver4 repositories with automatic repo selection by CPU
- [ ] COSMIC edition, then other desktops
- [ ] Own domain in front of the download.opensuse.org repo URLs
