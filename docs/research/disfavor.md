# Could libsolv's "disfavor" make removals stick with Recommends on? (tested 2026-12-11)

Run it yourself: `docker run --rm -v "$PWD/tests/disfavor:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Background: upstream feature request openSUSE/zypper#240 ("Take user removal of a package
into account", open since 2019-01-24). Maintainers rejected remembering removals
automatically. They suggested an explicit `rm --lock`-like option, not a hard lock, and
named libsolv's favor/disfavor as "the way to go".

## Does libzypp expose it?
No. libzypp's maintainer docs (`maintainer-docs/04-solver.md` §14.2, "verified" grep over
`zypp/zypp`) list `SOLVER_FAVOR`/`DISFAVOR` and `SOLVER_EXCLUDEFROMWEAK` among the libsolv
features libzypp does not use. Locks are plain INSTALL/ERASE jobs (§11), which is why a
lock on a later-required package is a conflict. zypper 1.14.102 has no option for it. The
string `disfavor` in libzypp 17.38.17 is, inferred, libsolv's testcase parser linked in.

## Would it work? (libsolv, zypper's own testcases)
Setup as in recommends-update.md: the user removed `leaf-a` (recommended by `meta`) and
`leaf-p1` (recommended by a pattern). v2 also recommends new `leaf-new`/`leaf-pnew`. A new
package `needy` Requires `leaf-a`. zypper wrote each command's solver testcase
(`--debug-solver`, recommends on); testsolv replayed it with the extra jobs.

| Command | zypper as is | + `disfavor leaf-a leaf-p1` | + `excludefromweak leaf-a leaf-p1` |
|---|---|---|---|
| `zypper dup` | leaf-a, leaf-p1 **come back**, + leaf-new, leaf-pnew | leaf-new, leaf-pnew only | leaf-new, leaf-pnew only |
| `zypper up` | leaf-a, leaf-p1 **come back**, + leaf-new, leaf-pnew | leaf-new, leaf-pnew only | leaf-new, leaf-pnew only |
| `zypper in needy` | needy, leaf-a | needy, leaf-a (no conflict) | needy, leaf-a (no conflict) |

## Conclusions
- In libsolv, both jobs do what onlyRequires can't: the removal sticks on `dup` and `up`,
  Recommends that are new in an update still arrive, and a package something Requires is
  still installed, with no lock conflict.
- Varanus can't use it without changing libzypp: no config key, lock type or plugin hook
  reaches these jobs. A patched libzypp would be a fork of the package manager.
- The upstream route: propose a libzypp feature (e.g. a "weak lock" stored like locks and
  passed as `SOLVER_DISFAVOR`/`EXCLUDEFROMWEAK`, plus `zypper rm --weak-lock`) on zypper#240.
  If it lands, Varanus could turn Recommends back on.
- Precedent (2026-12-11): dnf5 already ships this as `exclude_from_weak_autodetect`, on by
  default, with the same results as `excludefromweak` here (docs/research/dnf-weak.md).

Sources: https://github.com/openSUSE/zypper/issues/240 ,
https://github.com/openSUSE/libzypp/blob/master/maintainer-docs/04-solver.md
