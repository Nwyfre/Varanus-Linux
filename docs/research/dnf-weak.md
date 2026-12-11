# dnf5 keeps a removed Recommends away on upgrade (tested 2026-12-11)

Run it yourself: `docker run --rm -v "$PWD/tests/dnf-weak:/t:ro" openmandriva/minimal:rolling bash /t/test.sh`

Same setup as docs/research/recommends-update.md (zypper), on OpenMandriva ROME with
dnf5 5.4.2.1 and its defaults (`install_weak_deps = 1`, `exclude_from_weak_autodetect = 1`).
Local repo r1: `meta` 1 Recommends `leaf-a`; `needy` Requires `leaf-a`. Repo r2: `meta` 2
Recommends `leaf-a` and new `leaf-new`. Install meta, remove leaf-a, upgrade, install needy.

| Step | autodetect on (default) | autodetect off |
|---|---|---|
| `install meta` | leaf-a | leaf-a |
| `remove leaf-a` | - | - |
| `upgrade` (meta 1 → 2) | leaf-new only: **leaf-a stays removed** | leaf-a **comes back**, + leaf-new |
| `install needy` (Requires leaf-a) | leaf-a installed, no conflict | leaf-a, needy |

## Conclusions
- dnf5's default does what zypper can't (recommends-update.md) and what libsolv's
  `excludefromweak` did in testsolv (disfavor.md): a removal sticks, new Recommends still
  arrive, and a package something Requires still installs.
- With autodetect off, dnf behaves like zypper. So the difference is this one feature, not
  the solver. It is the precedent to cite on openSUSE/zypper#240.
- Inferred from the name and result, not read in dnf's source: autodetect treats any
  recommended-but-not-installed package as excluded from weak deps, so it does not need to
  remember who removed what.
