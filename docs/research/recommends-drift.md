# What Varanus misses by turning Recommends off: first full audit (tested 2026-12-11)

Run it yourself: `tools/recommends-drift --report report.md --details details.tsv` (needs
docker; about 40 s). The scheduled job is `.github/workflows/recommends-drift.yml`.

## Method
`tools/recommends-drift-solve` runs in a throwaway `opensuse/tumbleweed` container. It solves
two installs into empty `--installroot`s with `zypper in -D --debug-solver` (nothing is
installed), then replays each solver testcase through libsolv's `testsolv` with
`result transaction,problems,reason`. For every package in the result, testsolv prints why:
`unit`/`resolve` (required), or `recommended <dep> <by>` / `supplemented <dep> <by>`.
`<by>` is `@SYSTEM` when a hardware Supplements (modalias) matched the solving machine.

| Side | Set | Solver |
|---|---|---|
| Stock | Agama `tumbleweed.yaml`: `pattern:enhanced_base`, `pattern:selinux`, `os-prober`, NetworkManager, openSUSE-repos-Tumbleweed, sudo-policy-wheel-auth-self; KDE chosen (`pattern:kde`) | Recommends on |
| Varanus | `tests/installer/varanus-product.yaml` (`pattern:selinux` + mandatory_packages), varanus-gaming, `pattern:kde` as the stand-in for varanus-desktop-kde | `--no-recommends` (= `solver.onlyRequires`) |
| Both | openSUSE-release, kernel-default, snapper, btrfsprogs, grub2-x86_64-efi, shim (what Agama adds) | |

Without a product package in the set, the solver picks `Aeon-release`, so both sides name
`openSUSE-release` (the product file's `base_product: openSUSE`).

## Results (Tumbleweed snapshot 20261209)
| | Packages |
|---|---|
| Stock install | 2217 |
| Varanus install | 1619 |
| Only on stock | 1023 |
| ... of those through a Recommends or Supplements (roots) | 412 |
| ... roots whose recommender Varanus installs (need a decision) | 237 |
| ... roots recommended only by packages Varanus doesn't install (informational) | 165 |

The rest of the 1023 are what the roots require. The 237 include 36 x86-64-v3 library
variants (below). The largest groups: `patterns-kde-kde` (22: ark, dolphin, konsole, kate,
okular, spectacle, Firefox, discover6, the kde_* sub-patterns), `patterns-kde-kde_plasma`
(21: sddm-qt6, bluedevil6, kdeplasma6-addons, pam_kwallet6, plasma6-disks, ...),
`libgtk-3-0` (13), `plasma6-workspace` (11), `bash-completion` (10, all Supplements).
The full list is in the job's issue.

## Finding: no x86-64-v3 libraries on Varanus
Tumbleweed builds selected libraries a second time for x86-64-v3 (`libzstd1-x86-64-v3`,
`libopenssl3-x86-64-v3`, `python313-x86-64-v3`, ... 46 in the stock install). Each one
Supplements `<library> = <version> & patterns-glibc-hwcaps-x86_64_v3`. The Varanus solve
installs `patterns-glibc-hwcaps-x86_64_v3` (a hardware Supplements, see installer.md) but
**none** of the v3 libraries: plain Supplements don't apply under onlyRequires. 36 of them
belong to libraries Varanus installs.

Each v3 package Requires its library at the exact version-release (`libzstd1-x86-64-v3`
1.6.0-1.1 Requires `libzstd1 = 1.6.0-1.1`, tools/tw-pkg 2026-12-12), so
`Requires: (<lib>-x86-64-v3 if <lib>)` in varanus-base updates the pair together.

## Triage (2026-12-12, snapshot 20261210)
The 237 were decided with the user. Each skip, and each item parked for
varanus-desktop-kde, has its reason in `docs/recommends-baseline.txt`.

| Decision | Packages |
|---|---|
| varanus-base 0.6.1 Requires (plain, conditional, 36 hwcaps) | 79 |
| ... of those, conditionals whose trigger Varanus doesn't install (baselined until it does) | 5 |
| Parked for varanus-desktop-kde (baseline, `varanus-desktop-kde (planned)`) | 48 |
| Skipped with a reason | 102 |
| On hold: translations (needs a locale experiment), `plymouth-dracut` (branding) | 8 |

The `(s)` items follow one rule: a plain Supplements `A & B` becomes `(X if A)` in the meta
that owns B, so X still arrives only with A.

Checked 2026-12-12: the report re-run against the saved solve with the new baseline
(`tools/recommends-drift --from DIR`) leaves 82: the 74 that 0.6.1 installs, plus the 8 on
hold. A dry-run Requires-only install of the Varanus set with the locally built 0.6.1
(Varanus OBS repos added, `--allow-unsigned-rpm`) resolves with no problems, 1701 packages
(1618 before), and contains all 74. The real check is the drift job after 0.6.1 is published:
it should report only the 8 on hold.

Open from the triage: the audit solves in English, so `-lang` packages that arrive through
locale Supplements (`(foo and locale(de))`-style) never appear in it. Whether onlyRequires
ignores those too is untested. If it does, non-English Varanus installs lack most translations.

## Caveats
- Hardware Supplements depend on the machine that solves. This host has an AMD GPU, so
  `xf86-video-mach64`/`-r128` came in through `@SYSTEM`. A CI runner has no GPU.
- `pattern:kde` with Requires only is a stand-in. Swap it for varanus-desktop-kde once that
  package exists (`VARANUS_EXTRA` in `tools/recommends-drift`).
- Inferred, not read in libsolv's source: the reason recorded is the rule that first
  decided the package, so a package that is both recommended and required can show only
  `unit`. It then counts as required, and its recommender's own decision covers it.

Tools: libsolv-tools 0.7.41 (`testsolv`) and zypper from the opensuse/tumbleweed image of
2026-12-11. The reason kinds above are what testsolv printed, not taken from documentation.
