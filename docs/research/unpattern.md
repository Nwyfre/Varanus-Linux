# Removing patterns from an existing Tumbleweed install (tested 2026-12-09)

Run it yourself: `docker run --rm -v "$PWD/tests/unpattern:/t:ro" opensuse/tumbleweed bash /t/test.sh`

The `varanus-unpattern` package test (after `tools/local-build settings` and `unpattern`):
`docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/unpattern:/t:ro" opensuse/tumbleweed bash /t/install-test.sh`

Setup: recommends on (the image's `no-recommends.conf` removed), patterns `enhanced_base`
and `fonts_opt` installed. This also pulled in `base`, `minimal_base`, `documentation`,
`fips` and `sw_management`, so 7 pattern packages in total. Then all 7 were removed with
plain `zypper rm` (no `--clean-deps`).

| Case | Result |
|---|---|
| Packages the pattern install pulled in | listed in `/var/lib/zypp/AutoInstalled` (567 names) |
| `zypper packages --unneeded` before removal | 0 |
| ... after removing the 7 pattern packages | **83**, among them `acl`, `NetworkManager-tui`, `stix-fonts` |
| `zypper rm -u htop` after that | doesn't touch them (clean-deps covers only what the removed package pulled in) |
| `zypper rm -u -t pattern fonts_opt` | **removes the pattern's contents** (`stix-fonts`) |
| `zypper in X`, X already installed | no transaction; X stays auto-installed and unneeded |
| `zypper in -f X` (reinstall) | X becomes user-installed, no longer unneeded |
| Delete X's line from `AutoInstalled` | X user-installed, no longer unneeded; still so after a later zypper commit |

Non-pattern packages in repo-oss that **Require** a pattern package (all `solvable:requires`
of `dumpsolv` against every `patterns-*` provide), 2 hits:
- `cri-o` requires `patterns-base-apparmor`
- `sway-branding-openSUSE` requires `patterns-sway-sway`

## Conclusions
- Removing pattern packages leaves their contents installed but marks them unneeded
  (they were auto-installed and nothing installed requires them any more). Nothing
  removes unneeded packages by itself, but `zypper packages --unneeded`, YaST's
  "remove unneeded" and `zypper rm -u` on a pattern would offer to remove most of the
  system, base tools included.
- To unpattern safely, clear the auto-installed flag on what becomes unneeded:
  compare `zypper packages --unneeded` before and after removal.
- `zypper in` on an installed package doesn't clear the flag. `zypper in -f` does, but it
  re-downloads and reinstalls every package. Removing the names from `AutoInstalled`
  works, and libzypp keeps the edit when it rewrites the file after a later commit.
  The file is libzypp's internal state, not a documented interface (inferred: we found
  no zypper command that clears the flag without reinstalling).
- Clearing the flags can make *more* packages unneeded. In `install-test.sh`, clearing the
  79 newly unneeded packages made `chrony` and four `plymouth*` packages unneeded, though
  they weren't before. A second pass cleared them, and the unneeded list then matched the
  one from before the removal (84 kept). The cause is unknown (inferred: libsolv's handling
  of packages that are only recommended or supplemented). So repeat the compare-and-clear
  step until the list stops growing.
- A few packages Require a pattern, so removing that pattern also removes them.
  Third-party repos could add more. Check the removal plan with a dry run, and stop if
  it removes anything other than `patterns-*`.
- Not tested here (inferred): on a default Tumbleweed install `/var` is its own Btrfs
  subvolume and isn't part of snapper snapshots. So a rollback restores the pattern
  packages but not `AutoInstalled`. That is harmless, because the contents simply stay
  user-installed.

Sources: `zypper(8)` (`packages --unneeded`, `--clean-deps`), and the test run above.
