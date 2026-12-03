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
- No Packman or NVIDIA blob content; the first-boot helper offers them as opt-in.
- Changes must pass the QEMU boot test before `osc release` into `:Release`.
- Validate locally with `tools/tw kiwi-ng ... ` where feasible; heavy image builds run on OBS.
