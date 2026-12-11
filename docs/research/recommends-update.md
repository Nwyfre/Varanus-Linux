# Do real updates bring back removed Recommends? (tested 2026-12-11)

Run it yourself: `docker run --rm -v "$PWD/tests/recommends-update:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Follow-up to pattern-reinstall.md, which used `zypper in -f` to simulate a pattern update.
This test does a real update. Local repos r1 and r2 hold `meta` (a plain package) and
`patterns-test-pat` (provides `pattern()`). v1 Recommends two leaves each, and v2
Recommends the same plus one new leaf. Stock zypp settings, with recommends on. The user
removed `leaf-a` (recommended by meta) and `leaf-p1` (recommended by the pattern), then
v2 became available. Every case is a dry run (`-D`) from that same state.

| Trigger | Removed leaves come back? | New v2 Recommends installed? |
|---|---|---|
| `zypper dup` | **yes**, both | yes |
| `zypper up` | **yes**, both | yes |
| `zypper in other` (unrelated) | no | no |
| `zypper in -f meta` | **yes** (leaf-a) | yes |
| `zypper in -t pattern testpat` | **yes** (leaf-p1) | yes |
| `zypper inr` | **yes**, plus about 70 other Recommends the image skipped | - |
| `zypper verify` | no | - |
| `zypper dup` again after v2 is installed | no | - |

zypper source (openSUSE/zypper master, `src/solve-commit.cc`,
`set_ignore_recommends_of_installed`): `setIgnoreAlreadyRecommended(false)` only for `dup`
(with recommends) and `inr`. It is true for everything else, including `up`. `up` still
re-added the leaves, so the flag only covers Recommends of packages that stay as they are.
An updated package's Recommends are evaluated again.

libzypp 17.38.17's `solver.*` config keys (from the library's strings): allowVendorChange,
checkSystemFile, checkSystemFileDir, cleandepsOnRemove, dupAllow*, focus, noUpdateProvide,
onlyRequires, upgradeRemoveDroppedPackages, upgradeTestcasesToKeep. None controls this.

## Conclusions
- A removed package comes back each time any installed package that Recommends it is
  updated, by both `dup` and `up`. This isn't specific to patterns. On Tumbleweed, where
  packages update constantly, a removal doesn't stick.
- Only these prevent it: `solver.onlyRequires = true` (or `--no-recommends` on every
  call), a lock on the removed package, or removing every package that recommends it.
- pattern-reinstall.md's conclusion stands. Its `in -f` stand-in understated the problem,
  since plain package updates do it too.

Sources: https://github.com/openSUSE/zypper/blob/master/src/solve-commit.cc
