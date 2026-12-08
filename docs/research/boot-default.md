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

## Snapshot boots and snapper rollback (VM, 2026-12-08)
Run: `LAYOUT=flat tests/boot-default/vm-snapshot-test.sh` and `LAYOUT=submenu ...` (host,
QEMU; Secure Boot off). Image: Minimal-VM `kvm-and-xen` Snapshot20261206 (btrfs, snapper
0.13.1, grub2-snapper-plugin 2.16-6.1; combustion, not cloud-init), linked as
`build-out/vm/tw-kvm.qcow2`. `varanus-secureboot` 0.2.2, kernel-cachyos `7.3.7-4`,
kernel-default `7.3.7-1`.

How a snapshot boots (read from the image's `grub.cfg`, `/.snapshots/grub-snapshot.cfg`
and `/usr/lib/snapper/plugins/00-grub`):
- A normal boot already mounts a snapshot subvolume as `/` (`/@/.snapshots/1/snapshot`): the
  btrfs default subvolume. A snapshot path in the root mount doesn't mean a snapshot boot.
- The "Start bootloader from a read-only snapshot" entry sets `btrfs_subvol` and
  `extra_cmdline="rootflags=subvol=/@/.snapshots/N/snapshot"`, then runs `configfile` on the
  snapshot's own `boot/grub2/grub.cfg`. That menu loads the snapshot's frozen `grubenv` file,
  so it boots the `saved_entry` the snapshot was taken with.
- On btrfs, `grubenv` has `env_block=512+1`: a reserved block on the device that holds
  `next_entry` (so `grub2-reboot` reaches into the snapshot menu). `saved_entry` stays in
  each root's `grubenv` file.
- `/` of a snapshot boot is read-only (`touch /x`: Read-only file system); `/var` is its
  own subvolume and stays writable, so the unit's state file is shared with the real root.
- `snapper rollback` from a snapshot boot makes a writable copy the new default subvolume
  (`/@/.snapshots/7/snapshot` here). Its `grubenv` is the snapshot's, so the next normal boot
  runs the snapshot's default kernel.

With 0.2.1 (control run, `HELPER=` the 0.2.1 RPM, flat layout; 6 failures):
- Booting snapshot A (taken while kernel-default was the default) counted as a manual pick
  and set the preference to default in `/var`. The next normal boot booted kernel-cachyos
  and counted *that* as a pick, flipping it back.
- After `snapper rollback` to A the preference stayed default for good: boot 7 ran
  kernel-default with no key press.
- Seen by hand on 0.2.1: when the snapshot's saved entry isn't the unit's target,
  `update-bootloader` writes to the read-only root and the unit fails.

0.2.2 skips snapshot boots (`/`'s `subvolid` isn't `btrfs subvolume get-default /`; without
btrfsprogs, `rootflags=subvol=` on the kernel command line, replaced in 0.3.0 by a read-only
`/`: see "systemd-boot and grub2-bls") and records `/`'s subvolume
(`findmnt -no FSROOT /`) in its state; a kernel booted after the root changed isn't a pick.
26 checks per layout, 0 failures.

| Boot | How | Kernel booted | Unit |
|---|---|---|---|
| 2 | no key press | 7.3.7-4-cachyos | no change |
| 3 | snapshot A from the snapshot menu | 7.3.7-1-default | "booted from a snapshot", state file unchanged, unit not failed |
| 4 | no key press | 7.3.7-4-cachyos | no pick, preference cachyos |
| 5 | snapshot A, then `snapper rollback` | 7.3.7-1-default | (snapshot boot) |
| 6 | rolled-back root, no key press | 7.3.7-1-default | "root filesystem changed", default set back to cachyos |
| 7 | no key press | 7.3.7-4-cachyos | no pick |
| 8 | kernel-default picked once (`grub2-reboot`) | 7.3.7-1-default | pick: preference default |

`vm-unit-test.sh` (flat) and `vm-update-test.sh` (flat) also pass with 0.2.2 on the XFS
cloud image, where `/` is `/` and no snapshot boot is possible.

## systemd-boot and grub2-bls (VM, 2026-12-08)
Run: `LOADER=sdboot tests/boot-default/vm-bls-test.sh` and `LOADER=grub-bls ...` (host, QEMU;
Secure Boot off). Images: Minimal-VM `kvm-and-xen-sdboot` and `kvm-and-xen-grub-bls`
Snapshot20261206 (btrfs, snapper, sdbootutil 1+git20261111.77a75dc, systemd-boot 262.2),
linked as `build-out/vm/tw-kvm-sdboot.qcow2` and `tw-kvm-grub-bls.qcow2`.
`varanus-secureboot` 0.3.0, kernel-cachyos `7.3.7-4`, kernel-default `7.3.7-1` and `7.3.5-1`.

How Tumbleweed handles the default there (read from `/usr/bin/sdbootutil`,
`/usr/lib/bootloader/systemd-boot/default` and
`/usr/lib/module-init-tools/kernel-scriptlets/rpm-script` on the sdboot image):
- `LOADER_TYPE` in `/etc/sysconfig/bootloader` is `systemd-boot` or `grub2-bls`.
- Boot Loader Specification entries, one per kernel and snapshot:
  `opensuse-tumbleweed-<release>-<snapshot>.conf` on sdboot,
  `system-opensuse-tumbleweed-<release>-<snapshot>.conf` on grub2-bls (another entry token).
  Snapper snapshots get their own entries in the same menu (title "Snapper: ...").
- `sdbootutil list-kernels` prints `ok /lib/modules/<release>/vmlinuz -> <entry id>` for the
  running root's snapshot; `sdbootutil get-default` prints the default entry id.
- `update-bootloader --default ID` runs `sdbootutil set-default ID`. On systemd-boot 262 it
  writes the EFI variable `LoaderEntryPreferred` (seen in the VM); with a loader that lacks
  that feature, `LoaderEntryDefault`. On grub2-bls 2.13 and later `LoaderEntryDefault`
  (read from the code), else grubenv `default`.
- A kernel install runs `sdbootutil add-kernel` and then `sdbootutil set-default-snapshot`,
  which sets the snapshot's top entry, the newest version of any flavor: the same rule as
  classic GRUB. `snapper rollback` does the same for the new root (seen: the default became
  `...-7.3.7-4-cachyos-9.conf` on both loaders).
- Every systemd-boot entry, the normal one too, carries `rootflags=subvol=@/.snapshots/N/snapshot`,
  so the kernel command line doesn't tell a snapshot boot. In a snapshot boot `test -w /`
  fails (read-only subvolume): 0.3.0 uses that when btrfsprogs is missing.

Results, 29 checks per loader, 0 failures (0.2.2 on sdboot, control: 11 failures, "boot
loader 'systemd-boot' isn't handled"):

| Step | Kernel booted | Unit / default |
|---|---|---|
| kernel-cachyos added, preference set to default | | default 7.3.7-1-default |
| kernel-default 7.3.5 installed | | default stays 7.3.7-1-default |
| boot 3, no key press | 7.3.7-1-default | no pick |
| boot 4, `bootctl set-oneshot` of snapshot 7's kernel-cachyos entry | 7.3.7-4-cachyos | "booted from a snapshot", state unchanged |
| boot 5, no key press | 7.3.7-1-default | no pick |
| boot 6, after `snapper rollback 7` | 7.3.7-4-cachyos (sdbootutil's top entry) | "root filesystem changed", default back to 7.3.7-1-default |
| boot 7, no key press | 7.3.7-1-default | no pick |
| boot 8, `bootctl set-oneshot` of kernel-cachyos | 7.3.7-4-cachyos | pick: preference cachyos |

- The test doesn't show whether the 7.3.5 install moved the default to kernel-cachyos before
  the unit's file trigger moved it back; the rollback step shows sdbootutil choosing the top
  entry, and the unit correcting it.
- A one-shot boot (`LoaderEntryOneShot`) stands in for a pick from the menu; both loaders
  honor it.
- With 0.3.0, `vm-unit-test.sh` and `vm-snapshot-test.sh` (classic GRUB, flat) still pass.

## Secure Boot on systemd-boot and grub2-bls (VM, 2026-12-08)
Run: `LOADER=sdboot tests/boot-default/vm-bls-sb-test.sh` and `LOADER=grub-bls ...` (host,
QEMU; OVMF with Microsoft keys, root locked). Same images and kernels as above,
`varanus-secureboot` 0.3.0. 17 checks per loader, 0 failures.

| Step | Default | Boot |
|---|---|---|
| kernel-cachyos installed, cert not enrolled | 7.3.7-1-default ("needs its certificate enrolled") | |
| boot 2, no key press | | 7.3.7-1-default, preference stays cachyos |
| boot 3, `bootctl set-oneshot` of the unenrolled kernel-cachyos | | see below |
| cert enrolled (`varanus-secureboot`, MokManager), boot 4 | 7.3.7-4-cachyos (set at boot 4) | 7.3.7-1-default |
| boot 5, no key press | | 7.3.7-4-cachyos |

Booting the unenrolled kernel-cachyos (boot 3, screenshots in the log directory):
- systemd-boot: `Verification failed: Security Policy Violation`, then
  `Error loading EFI binary \opensuse-tumbleweed\7.3.7-4-cachyos\linux-...: Security violation`.
  shim's MokManager comes up ("Press any key to perform MOK management", 10 s), the machine
  reboots, and the menu boots the default (kernel-default) on its own. Inferred, not tested:
  with kernel-cachyos as the default this would repeat on every boot.
- grub2-bls: as classic GRUB, `shim_lock_verifier_write:210:bad shim loader signature` and
  `you need to load the kernel first`, then "Failed to boot both default and fallback
  entries. Press any key to continue..." It waits for a key (no ssh after 80 s; the test
  resets the VM).
- Either way, the kernel-default default while the cert isn't enrolled is what keeps an
  unattended boot working.

## Still to verify
- Nothing open for the default boot kernel in VMs. Hardware: roadmap "Boot kernel-cachyos
  on hardware".
