---
paths:
  - "settings/**"
  - "base/**"
  - "patterns/**"
  - "branding/**"
---

# System config packages (varanus-settings, -base, patterns, branding)

- `varanus-settings` and `varanus-base` are desktop- and CPU-target-agnostic. Anything
  KDE-specific goes in `varanus-desktop-kde`; COSMIC etc. get their own package later.
- Vendor files live under `/usr` and admins override in `/etc`. Typical homes:
  `/usr/lib/sysctl.d/`, `/usr/lib/udev/rules.d/`, `/usr/lib/modules-load.d/`,
  `/usr/lib/systemd/system-preset/`, `/usr/lib/systemd/{system,user}.conf.d/`,
  `/usr/lib/tmpfiles.d/`, `/usr/etc/zypp/zypp.conf.d/`. If unsure where Tumbleweed
  expects a component's vendor config, check in the container (/tw-pkg) first.
- File names: `NN-varanus-<topic>.conf`. Pick NN so stock Tumbleweed files are overridden
  but `/etc` drop-ins still win, and note the reasoning when it isn't obvious.
- Every setting gets a comment: what it does, why gamers benefit, source/benchmark if any.
- Keep Tumbleweed's safety defaults (SELinux, firewalld, snapper, CPU mitigations).
  Weakening one needs a decision in `docs/decisions.md` first.
- Each setting must be verifiable: a command that shows it took effect (sysctl -n …,
  cat /sys/…). Put those checks in `tests/<package>/`.
- `system-config.md` is a draft list. Verify each item against current Tumbleweed
  (does the package/setting already exist? is it already default?) before implementing.
- No patterns on installed systems (one exception: the glibc hwcaps trigger, decisions.md
  "Patterns and recommends"). `patterns/` is only an opt-in for existing
  Tumbleweed users; installed systems use explicit package lists and `varanus-base`.
- Branding: never "openSUSE" in product names, logos or os-release `NAME`; "based on
  openSUSE Tumbleweed" is fine in descriptions. Artwork is `CC-BY-SA-4.0`.
