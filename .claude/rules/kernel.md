---
paths:
  - "kernel-cachyos/**"
---

# kernel-cachyos

- Licensing: patches and config are `GPL-2.0-only`. Patches carry an
  `SPDX-License-Identifier: GPL-2.0-only` line in their header (above the diff).
- Built from kernel.org sources + the CachyOS patchset/config, adapted for openSUSE
  (SELinux, dracut, module signing). It is not layered on SUSE's `kernel-source`.
- Patch files: `NNNN-short-description.patch`, applied in numeric order, each with an
  origin line (upstream URL/commit or "Varanus") and a one-line reason.
- Don't hand-edit the full config. Keep the CachyOS config pristine and apply our
  changes as a small, commented overlay (fragment) so upstream bumps stay mechanical.
- Version bumps are automated (GitHub Action polls linux-cachyos + kernel.org). Changes
  that make bumps manual need a note in `docs/decisions.md`.
- Keep `_constraints` sized for the full build. Secure Boot signing goes through
  `pesign-obs-integration` with the OBS project cert. Never commit keys.
- KMPs (nvidia-open, xpadneo, xone) build against this flavor. Keep the flavor name stable.
- Full kernel builds are heavy: prefer OBS over `tools/local-build` and say so before
  starting a local one.
