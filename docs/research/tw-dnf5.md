# dnf5 on Tumbleweed (tested 2026-12-11)

Run it yourself: `docker run --rm -v "$PWD/tests/tw-dnf5:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Question: could Varanus use Tumbleweed's own dnf5 (5.4.2.1, repo-oss) next to or instead of
zypper, to get `exclude_from_weak_autodetect` (removed Recommends stay removed,
docs/research/dnf-weak.md)?

## What Tumbleweed ships (tools/tw-pkg, 2026-12-11)
- `dnf5`, `dnf5-plugins`, `dnf5daemon-server`, `dnf5-plugin-automatic`, `libdnf5-plugin-actions`.
- `rpm-repos-openSUSE-Tumbleweed`: dnf repo files in `/etc/yum.repos.d` (oss, non-oss, update;
  https, `gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-openSUSE`). No openh264 repo.
- `patterns-microos-base-dnf5` ("openSUSE MicroOS using DNF5"): Requires `dnf5`,
  `libdnf5-plugin-txnupd`, `(libdnf-repo-config-zypp or rpm-repos-openSUSE)`.
- `dnf5-actions-snapper`: pre/post snapper snapshots per transaction, "like zypper would do".
  Supplements `(dnf5 and snapper)`.
- `PackageKit-backend-dnf5` (Supplements `(PackageKit and libdnf5)`). Varanus ships no
  PackageKit (decisions.md), so this only matters if that changes.
- `/usr/share/dnf5/libdnf.conf.d/20-suse-defaults.conf`: `allow_vendor_change=False`,
  `best=False`, `pkg_gpgcheck`/`repo_gpgcheck=True`, `skip_if_unavailable=True`. Vendor
  drop-ins go in that directory, admin ones in `/etc/dnf/libdnf5.conf.d`.

## Results
| Check | Result |
|---|---|
| Defaults | `install_weak_deps = 1`, `exclude_from_weak_autodetect = 1`, `installonly_limit = 3`, `installonlypkgs` includes `multiversion(kernel)`, `clean_requirements_on_remove = 1`, `repo_gpgcheck = 1` |
| Repos, stock | none: dnf5 reads `/etc/dnf/repos.d`, `/etc/yum.repos.d`, `/etc/distro.repos.d`, `/usr/share/dnf5/repos.d` |
| `reposdir=/etc/zypp/repos.d` | parses zypp's files, then `repomd.xml GPG signature verification error: Signing key not found` (zypp files have no `gpgkey=`). Appending a `gpgkey=` line fixes it (probe, not in test.sh); dnf5 asks to import the key into its own keyring even though rpm already has it, so `-y` |
| `rpm-repos-openSUSE-Tumbleweed` | works: `makecache` ok, sees `kernel-default-7.3.8-1.1`, which provides `multiversion(kernel)` |
| `dnf5 distro-sync` after `zypper dup` | `Nothing to do.`: both tools agree on the same system |
| `dnf5 install 'pattern() = kde'` | resolves: 1738 packages, 4 GiB (with weak deps). Patterns are ordinary RPMs, so dnf5 installs them |
| zypp-installed packages, dnf5 reason | `External User`: dnf5 never autoremoves them |
| dnf5's installs in zypp | visible (shared rpmdb), but not in `/var/lib/zypp/AutoInstalled` |

Local repos (same setup as dnf-weak.md, plus Supplements like Tumbleweed's hwcaps libraries:
`libup-v3` Supplements `(libup = 2 and hwpat)` and arrives with a libup update; `libold-v3`
Supplements `(libold = 1 and hwpat)` for a libold that doesn't change). Tumbleweed's repos stay
enabled; `upgrade` and `distro-sync` gave the same result in every column.

| Step | autodetect off | autodetect on (default) | zypper `in --no-recommends`, then dnf5 |
|---|---|---|---|
| install meta (Recommends leaf-a), libup, libold, hwpat | leaf-a | leaf-a | - |
| remove leaf-a | - | - | (never installed) |
| upgrade to r2 (meta 2 adds Recommends leaf-new) | leaf-a **back**, leaf-new, libup-v3 | leaf-new, libup-v3 | leaf-new, libup-v3 |
| libold-v3 (new Supplements, nothing updated) | not installed | not installed | not installed |
| install needy (Requires leaf-a) | - | leaf-a installed | - |

zypper afterwards on the same system, stock settings: `up` and `dup` would bring both removed
leaf-a back; `up --no-recommends` installs nothing; only `inr` adds libold-v3 (68 packages in all,
mostly Recommends and hwcaps libraries the image skipped). So zypper also skips a new Supplements whose base doesn't change.

## Conclusions
- dnf5 on Tumbleweed works with Tumbleweed's own repo package and agrees with zypper on the
  same system. Nothing in this test needed a patch or a third-party repo.
- `exclude_from_weak_autodetect` treats "not installed" the same as "removed", so for a system
  installed by Agama with `onlyRequired` (Varanus), every Recommends skipped at install stays
  out, and Recommends that **new versions** add arrive by themselves, as do hwcaps libraries
  when their library updates. The drift job (recommends-drift.md) exists to catch exactly
  those new Recommends by hand.
- Autodetect does not block Supplements. A new Supplements package whose base doesn't change
  (libold-v3) isn't installed by dnf5 or by zypper `up`/`dup`; only `zypper inr` adds it.
- zypper can't be removed: `openSUSE-repos-Tumbleweed` (which Varanus installs, decisions.md
  "Installer") and `purge-kernels-service` Require it; `btrfsmaintenance` (kept) Requires
  libzypp. If both stay, a stock `zypper dup` undoes removals. Keeping Varanus's zypp
  onlyRequires drop-in prevents that (`up --no-recommends` installs nothing).

## Disfavor in dnf5? (probe, 2026-12-11)
No. dnf5 5.4.2.1 has no config key, Python binding or `Goal` method with "favor" in its
name, and the string is not in `libdnf5.so`. It has libsolv's sibling job instead:
`exclude_from_weak` (explicit list, empty by default) and `exclude_from_weak_autodetect`.
For removals the two jobs gave identical results in libsolv (docs/research/disfavor.md).
Untested idea: a Varanus vendor drop-in in `/usr/share/dnf5/libdnf.conf.d/` with
`exclude_from_weak = <packages>` would let Recommends stay on while Varanus excludes the
unwanted ones centrally.

## Costs if Varanus switched (not tested beyond the above)
- Two repo configs: zypp's (from openSUSE-repos-Tumbleweed, a zypp service) and dnf's (from
  rpm-repos-openSUSE-Tumbleweed). The Varanus OBS repos, and Packman/NVIDIA from the
  first-boot helper, would need dnf `.repo` files too, with `gpgkey=`.
- zypp commit plugins don't run on dnf5 transactions: `permissions-zypp-plugin` (`permctl
  --system` for /etc/permissions.local), `zypp-boot-plugin` (reboot-needed check),
  btrfsmaintenance's `btrfs-defrag-plugin.sh`, `snapper-zypp-plugin` (dnf5-actions-snapper
  replaces it; unverified on a real snapper setup).
- Kernels: dnf5 `installonly_limit = 3` and zypp's `purge-kernels.service` would both prune;
  how they interact (and with kernel-cachyos) is untested.
- Agama installs with libzypp; dnf5 only takes over after the first boot.
- Users following openSUSE docs type `zypper`. On a dnf5 Varanus that still works (with
  onlyRequires), but dnf5 wouldn't know what it installed.

## Sources
- tests/tw-dnf5/test.sh output, 2026-12-11, opensuse/tumbleweed image pulled the same day.
- tools/tw-pkg `info`/`search`/`rdeps`/`files` for the package facts above, 2026-12-11.
- Probes run once, not kept as tests: zypp repo files plus `gpgkey=`; contents of
  `20-suse-defaults.conf` and btrfsmaintenance's zypp plugin.
