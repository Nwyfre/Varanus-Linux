# Installer: Agama vs Calamares (checked 2026-12-10)

Decision: decisions.md "Installer": Agama (settled 2026-12-10 from this note).

What the installer must do (decisions.md): install without patterns and with Requires only;
add the Varanus OBS repos with their signing key; keep Tumbleweed's btrfs + snapper
root-on-snapshot, SELinux and bootloader setup; add zstd compression; put the first user in
the gaming groups; and queue the kernel-cachyos MOK cert with the password the user just
set ("kernel-cachyos MOK enrollment").

## Agama

Run it yourself (host, QEMU/KVM + OVMF, needs network, 20 min to 2 h):
`tests/installer/mirror-repos.py && MIRROR=1 tests/installer/agama-vm-test.sh` (`SECUREBOOT=0` for
plain UEFI; without `MIRROR=1` it uses OBS directly; `RESUME=1` re-attaches
to a run whose VM is still installing). Logs in `build-out/vm/agama-run/`.

Image: the stock Agama installer from `systemsmanagement:Agama:Release`, unmodified:
https://download.opensuse.org/repositories/systemsmanagement:/Agama:/Release/images/iso/agama-installer.x86_64-openSUSE.iso
(`agama-installer.x86_64-25.0.0-openSUSE-Build7.34.iso`, created 2026-11-19, sha256
`beda98e626ed05f024d829c5fe36c03c746989d2282b839a92319fef0f656bde`). It carries
`agama-25+727.31ebf67f3-167.8` and `agama-products-opensuse-25+690.c5cb3b637-94.1`.

How the test drives it:
- A second disk labelled `OEMDRV` holds `autoinst.json`. Agama loads it by itself at boot.
  Its only content is a pre script that lets the test's ssh key in, so nothing else is set.
- Over ssh: `tests/installer/varanus-product.yaml` goes to
  `/usr/share/agama/products.d/varanus.yaml` (what a Varanus image would ship), then
  `agama config load` of the "image" profile (product Varanus, `software.onlyRequired`,
  the three OBS repos as `extraRepositories` with `gpgFingerprints`, a post script), then
  the first user as a separate load, the way the web UI sets it. Then `agama install`.
- The post script `tests/installer/varanus-post.sh` (`chroot: false`) reads the first user
  from `agama config show`, adds them to `gamemode` and `lact`, and queues the
  kernel-cachyos cert with `mokutil --import`, using that user's password.
- Power off, boot the disk with the same UEFI variables, answer MokManager with the
  user's password, then check the installed system over ssh.

Findings while setting it up:
- Product file: agama-web-server stops at start-up when a product has no `icon:`.
  `default.svg` (agama-web-ui's neutral logo) works.
- Product YAML covers what we need: `mandatory_patterns: []` plus an explicit
  `mandatory_packages` list, `boot.default_efi_bootloader`, per-volume `mount_options`
  (`compress=zstd:1`), and the btrfs snapshot and subvolume layout.
- `agama config show` prints the first user's password in plain text when it was set
  unhashed, as the web UI does. A post script can therefore queue the MOK cert with
  it, and the password never has to be asked for twice.
- Download speed: `download.opensuse.org` hands home-project files to
  `downloadcontent2.opensuse.org` (home projects are not mirrored), which served 37-40 KB/s
  on 2026-12-10 to the VM and to the host alike. The limit is per connection: four parallel
  range requests got about 210 KB/s together. zypp fetches one file over one connection, so
  the 227 MB kernel-cachyos RPM alone takes about 95 min. A real installer image should
  carry our packages, or the repos need a faster host. For the test,
  `tests/installer/mirror-repos.py` copies the repos with 16 ranges per file (6.6 min on
  2026-12-10) and `MIRROR=1` serves the copy to the VM.

### Results (Secure Boot on, 2026-12-10)

Run 2026-12-10, `MIRROR=1`, product package list as in `varanus-product.yaml` at that
date (NetworkManager, kernel-cachyos, kernel-default, lact, openssh-server,
sudo-policy-wheel-auth-self, varanus-base; no patterns). Output: `build-out/vm/agama-test.out`.

| Check | Result |
|---|---|
| OEMDRV `autoinst.json` picked up at boot | pass |
| Our product file and image profile load (`onlyRequired`, 3 repos with `gpgFingerprints`, post script) | pass |
| `agama install` | rc 0, 3 min with the mirror (500 packages) |
| First user created | **no**: journal `Failed to create first user: CommandFailed("User creation failed: exit status: 127")`; the target has no `useradd`. `agama install` still returns 0 and raises no issue |
| Post script reads the first user's plain-text password | pass |
| Post script queues the kernel-cachyos cert with that password (`mokutil --import`, password on stdin) | pass, 1 pending request |
| Post script adds the user to `gamemode`, `lact` | fail: the user doesn't exist (above) |
| Bootloader | classic GRUB 2.16 (`LOADER_TYPE="grub2-efi"`) from `boot.default_efi_bootloader: grub2`; `GRUB_DEFAULT=saved`, `saved_entry=openSUSE Tumbleweed` |
| First boot: MokManager, enroll with the user's password | pass (Secure Boot on, cert "OBS Project" enrolled) |
| Default boot entry | kernel-cachyos 7.3.8-1-cachyos |
| `systemctl is-system-running` | running |
| btrfs root on snapshot, snapper `root` config | pass (`@/.snapshots/1/snapshot`) |
| `compress=zstd:1` from the product's `mount_options` | **ignored**: fstab says `defaults`. Tumbleweed's own product file has no `mount_options`; the profile has `storage` ... `filesystem.mountOptions` (config.schema.json on the ISO) |
| SELinux | **off**: no `getenforce`, kernel command line ends in an empty `security=` |
| zypper, shadow (`useradd`, `usermod`, `passwd`) in the target | **missing** |
| Patterns installed | `patterns-glibc-hwcaps-x86_64_v3` only |
| `50-varanus.conf` (onlyRequires) | pass |

Why the base system is missing: Tumbleweed's Agama product (`tumbleweed.yaml` on the ISO)
gets it from patterns. `mandatory_patterns: [enhanced_base]`, `selinux` as a user pattern
with `selected: true`, and `mandatory_packages` NetworkManager, openSUSE-repos-Tumbleweed,
sudo-policy-wheel-auth-self; `default_efi_bootloader: systemd-boot`. With onlyRequired
and no patterns, nothing pulls in what those patterns hold. In current Tumbleweed:
- `patterns-base-base` Requires shadow, rpm, systemd, util-linux, procps, pam and the
  rest of the core; it only recommends zypper. `patterns-base-sw_management` Requires zypper.
- `patterns-base-enhanced_base` Requires openssh and recommends about 100 tools (sudo,
  less, vim, curl, firewalld, update-bootloader, ...).
- `patterns-base-selinux` Requires policycoreutils, selinux-policy, selinux-tools,
  selinux-policy-base, selinux-autorelabel. Unverified: whether Agama also needs the
  pattern *selected* to write `security=selinux` to the kernel command line.

Run 3 (2026-12-10, `LOCAL_RPMS=build-out/base`, varanus-base 0.6.0 with the base system,
SELinux and tools Requires; `/` mount options in the profile's `storage`): the profile
with `storage` loaded, but the install stopped for 2 h on a question. `allowUnsigned` on a
repo covers its metadata only: zypp still asks "Signature verification failed [6-File is
unsigned]" (class `packageProvideError`, Retry/Ignore) for each unsigned package, and
`agama questions answers` is refused once installing ("expected Configuring"). The test now
loads Ignore answers for the local packages before `agama install`.

Runs 4 to 7 (2026-12-10, `MIRROR=1 LOCAL_RPMS=build-out/base`, Secure Boot on, 6-10 min
each). The preloaded Ignore answers work: the unsigned local package installs without a
question.

| Check | Run 4 (base 0.6.0) | After the fixes below |
|---|---|---|
| First user created, in wheel, gamemode, lact | pass | pass |
| zypper, shadow in the target | pass | pass |
| `compress=zstd:1` on `/` (profile `storage`) | pass, fstab `compress=zstd:1` | pass |
| btrfs root on snapshot 1, snapper `root` config | pass | pass |
| MOK cert queued with the user's password, enrolled at first boot | pass | pass |
| SELinux | **disabled**, cmdline `security=` | enforcing (run 5) |
| Patterns installed | `patterns-glibc-hwcaps-x86_64_v3` only | the same (allowed, below) |
| snapper-zypp-plugin, grub2-snapper-plugin, btrfsmaintenance, purge-kernels-service, iproute2, hostname | missing (checked in run 5) | installed (run 6) |
| Tumbleweed repos in the target | **none**: only the four Varanus repos | `openSUSE` service from openSUSE-repos-Tumbleweed (run 7) |
| `zypper in` makes a pre/post snapshot pair | not possible (no Tumbleweed repos) | pass, `zypp(zypper)` (run 7) |

Run 7 (all fixes, 654 packages, install 5 min): 29 checks, 0 failures; output in
`build-out/vm/agama-test.out`.

What each fix is, and why it was needed:
- **SELinux.** Agama decides the LSM from the software selection, not from packages:
  `set_selinux_config` in `rust/agama-manager/src/actions.rs` (agama-project/agama,
  read 2026-12-10) writes the kernel argument `security=selinux` only when
  `IsPatternSelected("selinux")`, else `security=`. The journal shows `kernel_args:
  {"selinux": "security="}` in run 4. The product now has `mandatory_patterns: [selinux]`
  and the post script removes `patterns-base-selinux` and `patterns-base-minimal_base`
  afterwards (their contents are all Required by varanus-base, so they stay). Run 5:
  `security=selinux` in `GRUB_CMDLINE_LINUX_DEFAULT`, `SELINUX=enforcing`,
  `/etc/selinux/.autorelabel` set, `getenforce` Enforcing after boot, no selinux pattern left.
- **hwcaps pattern.** `patterns-glibc-hwcaps-x86_64_v3` (55 bytes, Requires glibc) is
  installed although nothing selects it. It Supplements `glibc and
  namespace:modalias(cpu:...)`, a hardware condition, and zypp applies those even with
  `onlyRequired`. Plain package Supplements are not applied: `grub2-snapper-plugin`
  Supplements `(grub2 or grub2-common) and snapper`, both installed, and stayed out.
  (Inferred from these runs; libzypp's solver flags not read.) The test allows it.
- **Snapshot and base tools.** Agama adds `snapper` itself (journal: "Selecting
  resolvable: snapper"), nothing more. Tumbleweed gets the rest from weak dependencies and
  patterns: snapper Recommends snapper-zypp-plugin, btrfsprogs Recommends btrfsmaintenance,
  patterns-base-bootloader Requires `(grub2-snapper-plugin if snapper)`,
  patterns-base-base Requires purge-kernels-service and Recommends iproute2 and hostname.
  varanus-base 0.6.0 now Requires them, the boot menu plugin as
  `(grub2-snapper-plugin if grub2-x86_64-efi)` and `(sdbootutil-snapper if sdbootutil)`.
- **Tumbleweed repos.** Agama doesn't write the product's `installation_repositories` into
  the target. Tumbleweed's product lists `openSUSE-repos-Tumbleweed` in
  `mandatory_packages`; it adds the `openSUSE` repo index service (repo-oss, repo-non-oss,
  repo-openh264, update-tumbleweed). Checked by hand on the run 6 disk: with it installed,
  `zypper in tree` works and snapper shows the pair `zypp(zypper)`. Our product now lists
  it too, and varanus-base Requires the capability `openSUSE-repos` (any flavor, e.g. the
  `-NVIDIA` one) so it can't be removed.

Test harness notes: the first run's MOK step failed because QEMU `sendkey` needs `minus`
for `-` (fixed with `typetext` in `tests/lib/vm.sh`); MokManager then showed "Password
doesn't match", and the unenrolled kernel-cachyos stopped at "Verification failed:
Security Policy Violation" and a GRUB menu with no countdown, as in boot-default.md.

## Calamares

Read from `calamares-3.4.2-1.3` (Tumbleweed Oss, 2026-12-10); not run.
- No openSUSE configuration: `/etc/calamares/branding` and `/etc/calamares/modules` ship
  empty, and no `settings.conf` is included. Varanus would write and maintain the whole
  module sequence and every module config.
- The zypp backend is broken on current zypper. `packages/main.py` `PMZypp.install` runs
  `zypper --non-interactive --quiet-install install --auto-agree-with-licenses install
  <pkgs>`; zypper 2026-12-10 rejects it (`The flag --quiet-install is not known`, exit 2;
  checked in the tools container). The command would also ask for a package named
  `install`. We would need to patch it or install through `shellprocess`.
- Secure Boot: `bootloader/main.py` `install_secureboot` (`efiBootLoader: sb-shim`) only
  runs `efibootmgr -c` for an existing `shimx64.efi` ("roughly from openSUSE's install
  script"). It does not run `shim-install` or `update-bootloader`, and it has no
  sdbootutil/grub2-bls path and no MOK handling.
- No snapper or SELinux setup: no module mentions snapper or sdbootutil. SELinux appears
  only as a comment about labels when creating mount points and unpacking.
- So with Calamares, everything Tumbleweed's own installers do after partitioning
  (snapper root-on-snapshot, SELinux relabel, bootloader via `update-bootloader`, MOK) would
  be our own scripts.

## Sources
- Agama product schema: `/usr/share/agama/products.d/tumbleweed.yaml` in
  `agama-products-opensuse` (on the ISO above).
- Agama profile keys used: `agama config show` / `agama config load` on the ISO above.
- Agama SELinux switch: https://github.com/agama-project/agama/blob/master/rust/agama-manager/src/actions.rs
  (`set_selinux_config`, read 2026-12-10), consistent with the run 4 journal.
- Pattern contents: `tools/tw-pkg info patterns-base-base patterns-base-bootloader
  patterns-base-selinux patterns-base-minimal_base` (2026-12-10).
- Calamares: the `calamares-3.4.2-1.3` RPM's `usr/lib64/calamares/modules/` (bootloader,
  packages, mount, unpackfs `main.py`).
