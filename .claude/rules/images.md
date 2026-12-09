---
paths:
  - "images/**"
---

# KIWI images

- One KIWI description, one profile per desktop (`kde` now). Shared parts stay
  desktop-agnostic.
- Explicit package lists only. No patterns (`namedCollection`) and no recommends, so
  the installed system matches what `varanus-base` + the desktop package require.
- The ISO must check for x86-64-v3 (`/lib64/ld-linux-x86-64.so.2 --help` lists
  supported glibc-hwcaps) and refuse unsupported CPUs with a clear message.
- The v3 packages (arch `x86_64_v3`) install only when kiwi runs without
  `--target-arch` on a v3+ CPU: the `:Images` prjconf has `Target: x86_64-linux` (the
  x86_64_v3 Target inherited from `:Core` makes obs-build cross-build, which fails) and
  `Constraint: hardware:cpu:flag x86-64-v3` (decisions.md "CPU check", 4.).
- With `onlyRequired`, list `systemd` and `udev` explicitly (else the solver picks
  `systemd-mini`, which fails). Put `zypper` in the bootstrap (on OBS kiwi gets only the
  packages the description names, verified 2026-12-09), and `ca-certificates-mozilla`
  too when building locally from https repositories.
- No Packman or NVIDIA blob content; the first-boot helper offers them as opt-in.
- Changes must pass the QEMU boot test before `osc release` into `:Release`.
- Validate locally with `tools/tw kiwi-ng ... ` where feasible; heavy image builds run on OBS.
