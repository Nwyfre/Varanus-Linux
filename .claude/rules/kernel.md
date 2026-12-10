---
paths:
  - "kernel-cachyos/**"
---

# kernel-cachyos

- Licensing: patches and config are `GPL-2.0-only`. Patches carry an
  `SPDX-License-Identifier: GPL-2.0-only` line in their header (above the diff).
- Built from the pre-patched, PGP-signed `CachyOS/linux` release tarball (+ `.asc`,
  checked against the CachyOS keys in decisions.md "Kernel"), fetched server-side on OBS,
  plus CachyOS's config, adapted for openSUSE (SELinux, dracut, module signing). Not
  layered on SUSE's `kernel-source`. Never commit the tarball.
- Compiler: GCC (like `linux-cachyos-gcc`). Switching to clang/ThinLTO is a recorded
  decision, because KMPs must use the same compiler.
- Patch files: `NNNN-short-description.patch`, applied in numeric order, each with an
  origin line (upstream URL/commit or "Varanus") and a one-line reason.
- Don't hand-edit the full config. Keep the CachyOS config pristine and apply our
  changes as a small, commented overlay (fragment) so upstream bumps stay mechanical.
  `config.cachyos` = linux-cachyos's `config` + a 3-line header; `config.varanus` = the
  overlay, which `apply-config.sh` enforces (a dropped line fails `%prep`). Mirror what
  linux-cachyos-bore's `prepare()` really applies, not what its options suggest. BORE is
  `0008-sched-bore-cachy.patch` from `cachyos/kernel-patches` (not in the tarball): on a
  bump, refetch it and match linux-cachyos-bore's `b2sums` (decisions.md "kernel-cachyos scheduler").
- Version bumps are automated (GitHub Action polls linux-cachyos-bore + `CachyOS/linux` releases). Changes
  that make bumps manual need a note in `docs/decisions.md`.
- Keep `_constraints` sized for the full build. Secure Boot signing goes through
  `pesign-obs-integration` with the OBS project cert. Never commit keys.
- KMPs (nvidia-open G07, xpadneo, xone) build against this flavor. Keep the flavor name stable.
  They are KMP-only copies of Factory specs at Factory's versions (decisions.md "KMPs for kernel-cachyos").
  Installed via `(… -kmp-cachyos if kernel-cachyos)` requires in varanus-gaming and
  varanus-nvidia, never a plain require (decisions.md "KMP install").
- Full kernel builds are heavy: prefer OBS over `tools/local-build` and say so before
  starting a local one (about 32 min on 24 cores). Local builds don't fetch `#!RemoteAsset`
  sources: build a copy of the dir in `build-out/` with the tarball + `.asc` added.
  Then run `tests/kernel-cachyos/install-test.sh` on the RPMs.
- `/usr/sbin` isn't in the rpmbuild PATH: call `%{_sbindir}/depmod`, `modinfo`, `modprobe`.
