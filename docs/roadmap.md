# Roadmap

Check items off as they're completed. `/handoff` updates this file at the end of each session.

## Next up
1. openSUSE account (user action, at idp.opensuse.org)
2. `osc` in a Tumbleweed container, captured as an `/osc` project skill
3. OBS project skeleton in `obs/`

## Phase 0: Setup
- [x] Local repo + layout; GitHub repo `Nwyfre/Varanus-Linux` (private; origin uses HTTPS + repo-local `gh` credential helper)
- [x] License: MIT + SPDX exceptions + TRADEMARKS.md
- [x] `/handoff` project skill
- [x] First commit + push
- [ ] (user action) `gh auth refresh -h github.com -s workflow`. Without it, pushes
      touching `.github/workflows/` are rejected. Needed before Phase 1's GitHub Action
- [ ] openSUSE account (user)
- [ ] `osc` in a Tumbleweed container; document as a project skill
- [ ] OBS project skeleton: meta + prjconf in `obs/`, applied with `osc meta`
- [ ] Make the GitHub repo public (needed before OBS pulls sources)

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
