# Roadmap

Check items off as they're completed. `/handoff` updates this file at the end of each session.

## Next up
1. varanus-settings 0.2.0 (zram) is built locally and install-tested, but not yet pushed.
   Its push is the push-sync test: `tools/tw osc log home:johnny_swingdice:Varanus:Core varanus-settings`
   should show r2 at 0.2.0, then `osc results` succeeded. Record the result in the
   /osc skill and decisions.md "Source delivery" (fallback: per-package runservice webhook)
2. Next `system-config.md` items for varanus-settings (verify against Tumbleweed first)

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
- [ ] `.obs/workflows.yml` (pushed 2026-12-04; webhook push delivery 200 OK): verify
      `trigger_services` re-syncs scmsync packages on a push that changes `settings/` (fallback: per-package runservice webhook)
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
      page-cluster 0; local build + install test pass (2026-12-04)
- [ ] varanus-settings: remaining `system-config.md` items
- [ ] Run `tests/varanus-settings/verify.sh` on a booted Varanus system
- [ ] varanus-base (hard requires on essentials)
- [ ] x86-64-v3 CPU check (refuse on unsupported CPUs)
- [ ] "Unpattern" helper for existing Tumbleweed users
- [ ] Recommends audit for gaming packages

## Phase 3: Gaming
- [ ] Gaming package set; package what Tumbleweed lacks or has outdated (scx, ananicy-cpp + rules, Proton)

## Phase 4: Optimized
- [ ] `:Optimized` with curated `_link`s to openSUSE:Factory; `x86_64_v3` repo pathing to
      `:Core/x86_64_v3` to inherit the v3 Optflags; i586 at baseline

## Phase 5: Images + release
- [ ] varanus-desktop-kde, branding, release package
- [ ] Installer decision (Calamares vs Agama)
- [ ] KIWI live ISO (one description with a profile per desktop)
- [ ] First-boot helper (Packman / NVIDIA opt-in)
- [ ] QEMU boot test in GitHub Actions → `osc release` into `:Release`

## Later
- [ ] x86_64_v4 + znver4 repositories with automatic repo selection by CPU
- [ ] COSMIC edition, then other desktops
- [ ] Own domain in front of the download.opensuse.org repo URLs
