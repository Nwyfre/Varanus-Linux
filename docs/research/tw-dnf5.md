# dnf5 on Tumbleweed (tested 2026-12-11, incomplete)

Run it yourself: `docker run --rm -v "$PWD/tests/tw-dnf5:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Question: could Varanus use Tumbleweed's own dnf5 (5.4.2.1, repo-oss) instead of zypper, to
get `exclude_from_weak_autodetect` (removed Recommends stay removed, docs/research/dnf-weak.md)?
Tumbleweed also ships `dnf5-actions-snapper`, `dnf5-plugin-txnupd`, `dnf5daemon-server`, and
`libdnf-repo-config-zypp` (for libdnf/dnf4 only).

## Verified so far
| Check | Result |
|---|---|
| Defaults | `install_weak_deps = 1`, `exclude_from_weak_autodetect = 1`, `allow_vendor_change = 0`, `installonly_limit = 3`, `installonlypkgs` includes `multiversion(kernel)`, `clean_requirements_on_remove = 1` |
| Repos, default `reposdir` | none: dnf5 reads `/etc/dnf/repos.d`, `/etc/yum.repos.d`, `/etc/distro.repos.d`, `/usr/share/dnf5/repos.d` |
| `reposdir=/etc/zypp/repos.d` | parses zypp's files: repo-oss, repo-update, repo-non-oss, repo-openh264 |
| Then any install | fails: `repomd.xml GPG signature verification error: Signing key not found`. zypp repo files have no `gpgkey=` |

## Still to test (next run)
- Add `gpgkey=` (Tumbleweed's keys, e.g. under `/usr/lib/rpm/gnupg/keys/`) and rerun the
  local-repo cases: removed leaf after upgrade and distro-sync, `install needy`.
- Whether `kernel-default` really shows `multiversion(kernel)` (the query printed 0, maybe
  only because repos failed to load).
- zypper afterwards: dnf5 doesn't write `/var/lib/zypp/AutoInstalled` (inferred from the
  failed run, recheck); whether `zypper up`/`dup` brings the removed leaf back.
- What zypp-only features dnf5 lacks: repo services (openSUSE-repos), vendor classes
  (Packman), `purge-kernels`, patterns, Agama/YaST integration.
