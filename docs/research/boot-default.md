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

## `update-bootloader --default` with `GRUB_DEFAULT=saved` (VM, 2026-12-07)
Run: `tests/boot-default/vm-saved-default-test.sh` (host, QEMU; Secure Boot off).
kernel-cachyos `7.3.7-4` installed next to kernel-default `7.3.7-1`, so cachyos is entry 0.
`GRUB_DEFAULT=saved`, then for each case: `update-bootloader --default ENTRY`,
`update-bootloader --refresh` (grub2-mkconfig, which ends with grub2-check-default), reboot
without touching the menu.

| `saved_entry` | After refresh | Booted |
|---|---|---|
| unset | unset | 7.3.7-4-cachyos (entry 0) |
| id path `gnulinux-advanced-<uuid>>gnulinux-7.3.7-1-default-advanced-<uuid>` | unchanged | 7.3.7-1-default |
| title path `Advanced options for openSUSE Tumbleweed Minimal>openSUSE Tumbleweed Minimal, with Linux 7.3.7-1-default` | unchanged | 7.3.7-1-default |
| `no-such-entry` | unchanged | 7.3.7-4-cachyos (entry 0) |
| stale id path (kernel `0.0.1-1-default`, not installed) | unchanged | not booted |
| stale title path (same kernel) | rewritten to `...with Linux 7.3.7-4-cachyos` | not booted |

- `update-bootloader --default` works with `GRUB_DEFAULT=saved`: pbl's `grub2/default` runs
  `grub2-set-default`, and GRUB honors id paths and title paths alike.
- grub2-check-default (grub2 2.16-6.1, read in full) lists menu **titles** only. A saved
  title that no longer exists is replaced by the first entry of its submenu, which is the
  newest kernel of any flavor. An id path never matches a title, so the script leaves it
  alone, valid or stale; a stale id makes GRUB boot entry 0.
- Titles carry the distro name (`GRUB_DISTRIBUTOR`/os-release; "Minimal" in the cloud
  image). Ids carry the root filesystem UUID. Both forms must be read from `grub.cfg`, not
  composed.

## Trigger order under zypper (container, 2026-12-07)
Run: `docker run --rm -v "$PWD/tests/boot-default:/t:ro" -v "$PWD/build-out/obs-kernel:/k:ro"
opensuse/tumbleweed bash /t/trigger-order.sh`.
rpm 4.20.1-12.1, libzypp 17.38.17, zypper 1.14.102, suse-module-tools-scriptlets 16.1.7,
update-bootloader 1.28, `LOADER_TYPE="grub2"`. dracut, grub2-mkconfig and
grub2-check-default are loggers; a probe package has `%filetrigger*` and `%transfiletrigger*`
on `/usr/lib/modules`.

| Case | Order |
|---|---|
| install kernel-default | filetriggerin, dracut (`%post`), mkconfig, check-default, `dracut --regenerate-all` (`%posttrans`), **transfiletriggerin** |
| install kernel-cachyos + htop, one zypper run | filetriggerin, dracut, mkconfig, check-default, **transfiletriggerin** |
| remove kernel-cachyos | filetriggerpostun, mkconfig, check-default, **transfiletriggerpostun** |
| remove kernel-default + htop, one zypper run | filetriggerpostun, mkconfig, check-default, **transfiletriggerpostun** |

- On classic GRUB the kernel refreshes `grub.cfg` in its own `%post`/`%postun`
  (`rpm-script` > `bootloader_entry add|remove` > pbl `config`). Its `%posttrans` only builds
  initrds flagged in `/run/regenerate-initrd` (KMPs set `INITRD_IN_POSTTRANS`).
- `%transfiletriggerin` and `%transfiletriggerpostun` on `/usr/lib/modules` run last, after
  every refresh and after `%posttrans`, so a unit started from them sees the final
  `grub.cfg` and its default is not rewritten afterwards.
- Not covered: KMP installs alone (no kernel files, so no trigger on `/usr/lib/modules`;
  they don't add menu entries either), and sdbootutil systems.

## The default-boot-kernel unit (VM, 2026-12-07)
Run: `tests/boot-default/vm-unit-test.sh` (host, QEMU; Secure Boot on, Microsoft keys, root
locked). `varanus-secureboot` 0.2.0 from `tools/local-build secureboot`, kernel-cachyos
`7.3.7-4`, kernel-default `7.3.7-1`, `GRUB_DEFAULT=saved`. 25 checks, 0 failures.

| Step | `saved_entry` | Boot (no key press unless stated) | Preference |
|---|---|---|---|
| helper installed (file trigger, no cachyos yet) | 7.3.7-1-default | | cachyos |
| kernel-cachyos installed, cert not enrolled | 7.3.7-1-default ("needs its certificate enrolled") | 7.3.7-1-default | cachyos |
| cert queued by the helper, MokManager | 7.3.7-4-cachyos (set at that boot) | 7.3.7-1-default | cachyos |
| next boot | | 7.3.7-4-cachyos | cachyos |
| kernel-default picked in the boot menu | 7.3.7-1-default | 7.3.7-1-default | default |
| next boot | | 7.3.7-1-default | default |
| kernel-cachyos removed, then reinstalled | 7.3.7-1-default after both | | default |

- The safety net works: an unenrolled kernel-cachyos no longer ends at "bad shim loader
  signature". Booting kernel-default because of it doesn't count as a pick.
- After enrollment, the first boot is still kernel-default (the default set before the
  reboot). The unit switches the default at that boot; the next boot is kernel-cachyos.
- With a saved submenu path, GRUB highlights "Advanced options" in the top menu (not the
  first entry), and inside the submenu the saved kernel. The countdown boots it.
- Removing kernel-cachyos with root locked makes zypper exit non-zero: the kernel's own
  cert `%postun` (`mokutil --delete`) fails. The package is removed anyway. Not ours.
- Version order within a flavor (`7.3.10` above `7.3.9`) was checked against a sample
  `grub.cfg` only. A real same-flavor update: see "Same-flavor kernel update".

## Flat menu: `GRUB_DISABLE_SUBMENU=y` (VM + package, 2026-12-07)
Decision: decisions.md "GRUB menu". Run: `LAYOUT=flat tests/boot-default/vm-unit-test.sh`
and `LAYOUT=submenu ...` (host, QEMU; same setup as above, `varanus-secureboot` 0.2.1 from
`tools/local-build secureboot`). Screenshots: `build-out/vm/default-unit-<layout>/`.
- grub2 2.16-6.1 `10_linux` honors `GRUB_DISABLE_SUBMENU` (`y`, `yes` or `true`): no
  "simple" entry, no submenu; each kernel is a top-level `menuentry` with the id
  `gnulinux-<release>-advanced-<uuid>`, followed by its recovery entry.
- Recovery entries use `GRUB_CMDLINE_LINUX_RECOVERY`, which defaults to `single` (not
  `nomodeset`), plus `GRUB_CMDLINE_LINUX`, without `GRUB_CMDLINE_LINUX_DEFAULT`.
- `grub2-mkconfig` sources only `/etc/default/grub`; there is no drop-in directory.
- Both layouts: all 24 checks of the unit test pass. In the flat menu GRUB highlights
  the saved kernel itself: kernel-cachyos at boot 5, and kernel-default (the third entry,
  after kernel-cachyos and its recovery entry) at boot 6, after the manual pick.

## Same-flavor kernel update (VM, 2026-12-08)
Run: `LAYOUT=flat tests/boot-default/vm-update-test.sh` and `LAYOUT=submenu ...` (host,
QEMU; Secure Boot off). `varanus-secureboot` 0.2.1, kernel-cachyos `7.3.7-4`, kernel-default
`7.3.5-1.1` from `download.opensuse.org/history/20261125/` and `7.3.7-1.1` from the live repo.
10 checks per layout, 0 failures.

| Step | Kernels installed | `saved_entry` | Boot |
|---|---|---|---|
| kernel-cachyos + kernel-default 7.3.5 added to the image | 7.3.5, 7.3.7 default; cachyos | 7.3.7-4-cachyos | 7.3.7-4-cachyos |
| image's 7.3.7 default removed, preference set to default | 7.3.5 default; cachyos | 7.3.5-1-default | |
| `zypper up kernel-default` | 7.3.5, 7.3.7 default; cachyos | 7.3.7-1-default (file trigger) | 7.3.7-1-default, no key press |

- The update moves the default to the new kernel of the preferred flavor, from the
  `%transfiletriggerin`, and booting it doesn't count as a manual pick (preference stays).
- The cloud image ships `kernel-default-base`; `zypper up kernel-default` installs
  `kernel-default` next to it. The unit goes by kernel release, so the package name doesn't
  matter.

## Still to verify
- grub2-bls and systemd-boot (sdbootutil default handling).
- Snapshot boots from the snapper menu: the snapshot's kernel could look like a manual pick.
