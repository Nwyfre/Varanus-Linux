# Default boot kernel on Tumbleweed (checked 2026-12-07)

Decision: decisions.md "Default boot kernel: kernel-cachyos, then the user's last pick,
kernel-default until the cert is enrolled".

Run it yourself (host, QEMU only; inputs as in `tests/kernel-cachyos/vm-boot-test.sh`):
`tests/boot-default/vm-fallback-test.sh`.

## How Tumbleweed picks the default (classic GRUB2)
Read from grub2-common 2.16-6.1, update-bootloader 1.28-1.1, and the Minimal-VM Cloud image
(Snapshot20261204).
- `/etc/default/grub` ships `GRUB_DEFAULT=0`, and the cloud image keeps it. grubenv is empty.
- `/etc/grub.d/10_linux` reverse-version-sorts every `/boot/vmlinuz-*` of all flavors. The
  newest becomes the top-level entry (index 0), and all kernels, recovery entries included,
  go in the "Advanced options" submenu. So the default is whichever kernel sorts highest:
  `7.3.7-4-cachyos` beats `7.3.7-1-default` today only by release number.
- `GRUB_TOP_LEVEL` (upstream knob, exported by `grub2-mkconfig`) moves a given kernel to the
  top. It is read only from `/etc/default/grub`.
- `update-bootloader --default ENTRY` runs `/usr/lib/bootloader/<loader>/default`. For
  `grub2` and `grub2-efi` this is `grub2-set-default`, which writes `saved_entry` to grubenv.
  GRUB reads it only with `GRUB_DEFAULT=saved` (`00_header`).
- `grub2-mkconfig` ends by running `grub2-check-default`: if `saved_entry` names a
  `submenu>entry` that no longer exists, it picks the first entry of that submenu, which is the
  newest kernel of any flavor.

## Unenrolled kernel-cachyos under Secure Boot (VM, 2026-12-07)
Secure Boot on (Microsoft keys), root locked, `kernel-cachyos-7.3.7.2-4.1` installed, cert
not enrolled.
- GRUB prints `shim_lock_verifier_write:210:bad shim loader signature`, then
  `you need to load the kernel first` for the initrd, and "Press any key to continue". The
  prompt timed out by itself (the next screenshot, about 8 s later, had moved on).
- With no `fallback`, GRUB returns to its menu **without a countdown**. The user must open
  Advanced options and pick kernel-default.

## GRUB `fallback` (VM + source, 2026-12-07)

| `fallback` value | Result |
|---|---|
| `gnulinux-advanced-<uuid>>gnulinux-7.3.7-1-default-advanced-<uuid>` (submenu path) | "Failed to boot both default and fallback entries", then the menu |
| `varanus-fallback` (id of a top-level copy of the kernel-default entry) | same |

Both runs done by hand first, then reproduced by the script (no boot within 20 s in either
variant; screenshots `build-out/vm/fallback/{path,id}-*.png`).

Why, from `grub-core/normal/menu.c` in the grub2-2.16-6.1 source RPM:
- `get_and_remove_first_entry_number()` parses `fallback` with `grub_strtoul` only. Anything
  that isn't a number is dropped, so titles, ids and submenu paths never work. (`default` goes
  through `get_entry_number()`, which also matches titles and ids.)
- `grub_menu_execute_with_fallback()` is used only on autoboot. A keypress during the
  countdown unsets `fallback`.
- A working fallback would need a top-level entry at a known index (numbers count top-level
  entries, and the Advanced submenu is one of them). That means a generated entry and an index
  computed at `grub2-mkconfig` time. Not built.

## Still to verify
- `update-bootloader --default` with `GRUB_DEFAULT=saved`, and which entry string to pass
  (id path or title path).
- Whether a `%transfiletriggerin`/`un` on kernel images runs after the kernel's `%posttrans`
  bootloader refresh (and `grub2-check-default`). Known so far: it runs after `%post`
  (docs/research/secureboot.md).
- grub2-bls and systemd-boot (sdbootutil default handling).
- Snapshot boots from the snapper menu: the snapshot's kernel could look like a manual pick.
