# Roadmap

Check items off as they're completed. `/handoff` updates this file at the end of each session.

## Next up
1. OBS project skeleton in `obs/`: `home:johnny_swingdice:Varanus` (container) + `:Core`
   meta and prjconf (`x86_64_v3` repo, path `openSUSE:Factory/snapshot`); apply with
   `osc meta` (/osc skill; read `obs-reference.md` first)
2. `varanus-settings` as the first scmsync package (/new-package). Verify each
   `system-config.md` item against current Tumbleweed with /tw-pkg before writing it
3. (user action) GitHub fine-grained token + OBS workflow token + webhook (Phase 0 item),
   needed before `.obs/workflows.yml` can sync packages on push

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
- [ ] (user action) GitHub fine-grained token (Contents: read, Commit statuses: read+write),
      then `osc token --create --operation workflow --scm-token …` in your own terminal,
      then a GitHub webhook to `https://build.opensuse.org/trigger/workflow?id=<id>`
      (Pull requests + Pushes). See `.claude/skills/osc/obs-reference.md`
- [ ] `.obs/workflows.yml`: sync packages on push to main; verify `trigger_services`
      re-syncs scmsync packages (fallback: per-package runservice webhook)
- [ ] OBS project skeleton: meta + prjconf in `obs/`, applied with `osc meta`
- [x] GitHub repo public (2026-12-03), so OBS can clone it
- [ ] (user action, optional) Persist osc trust for `openSUSE:Tumbleweed`: run one
      `osc build` in your own terminal and pick `1` at the trust prompt (see /osc skill)

## Phase 1: kernel-cachyos
- [ ] Spec from upstream + CachyOS patchset/config, adapted for openSUSE (SELinux, dracut, module signing)
- [ ] `_constraints` for large build workers
- [ ] Secure Boot signing via pesign-obs-integration; MOK enrollment docs
- [ ] GitHub Action: poll linux-cachyos + kernel.org → update spec → push → OBS builds
- [ ] KMPs: nvidia-open, xpadneo, xone

## Phase 2: Core
- [ ] varanus-settings (see `system-config.md`)
- [ ] varanus-base (hard requires on essentials)
- [ ] x86-64-v3 CPU check (refuse on unsupported CPUs)
- [ ] "Unpattern" helper for existing Tumbleweed users
- [ ] Recommends audit for gaming packages

## Phase 3: Gaming
- [ ] Gaming package set; package what Tumbleweed lacks or has outdated (scx, ananicy-cpp + rules, Proton)

## Phase 4: Optimized
- [ ] `:Optimized` with curated `_link`s to openSUSE:Factory; `x86_64_v3` repo with v3 Optflags; i586 at baseline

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
