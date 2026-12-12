# Translations under onlyRequires (tested 2026-12-12)

Run it yourself: `docker run --rm -v "$PWD/tests/lang-onlyrequires:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Question: does `solver.onlyRequires` (`--no-recommends`) drop the `-lang` packages Tumbleweed
installs for the user's language? The Recommends audit (recommends-drift.md) solves in
English, so it can't show this.

Setup: opensuse/tumbleweed image of 2026-12-12, its no-recommends drop-in removed. Dry-run
install of `snapper dolphin konsole kate libQt6Core6 plasma6-workspace`, Recommends on and
off, first with no requested locale and then after `addlocale de`.

How `-lang` packages declare it: `Provides: locale(<pkg>:<lang>)` (e.g. `snapper-lang`
provides `locale(snapper:de)`), libsolv's locale namespace, not a plain Supplements.
`qt6-translations` provides no `locale()` at all. `libQt6Core6` only Recommends it.

## Results
| Requested locale | Packages (Recommends / onlyRequires) | Translation packages (Recommends / onlyRequires) | `-lang` lost although its package is installed |
|---|---|---|---|
| none | 1173 / 698 | 9 / 0 | kf6-kauth-lang, kf6-kuserfeedback-lang, konsole-part-lang, libKF6Baloo6-lang, snapper-lang |
| de | 1302 / 777 | 138 / 79 | none |

Translation packages only the Recommends install has, beyond the above: none-locale:
`desktop-translations`, `qt6-translations`; de: `qt6-translations`.

## Conclusions
- The locale namespace still applies under onlyRequires. With `de` requested, every `-lang`
  of an installed package arrives (by name match `<pkg>-lang`; translations named after a
  different package, such as `qtkeychain-qt6-lang`, are not covered by that check).
  The 59 fewer translation packages belong to packages only the Recommends install has.
- Without a requested locale, plain Recommends still pull 9 translation packages into an
  English install, where they do nothing. These are the audit's held `-lang` items: skips.
- `qt6-translations` is lost in every language: no `locale()` provides, only libQt6Core6's
  Recommends. Without it Qt's own strings (standard dialog buttons, file dialogs) stay
  English. Fix: `(qt6-translations if libQt6Core6)` in varanus-base 0.6.2 (decided with the
  user 2026-12-12).
- Same for `qtkeychain-qt6-lang` (checked 2026-12-12 with tools/tw-pkg): it provides only
  `qtkeychain-qt6-lang-all`, no `locale()`, and only libqt6keychain1 Recommends it. Fix:
  `(qtkeychain-qt6-lang if libqt6keychain1)` in varanus-base 0.6.2. So a `*-lang` glob in
  the drift baseline would be wrong; the baseline lists the checked names.
- Unverified: that an Agama install in another language sets zypp's requested locales
  (`/var/lib/zypp/RequestedLocales`) on the installed system. Check in the installer VM test.
- Cosmetic: the script's `requested:` line prints empty (its parse of `zypper locales`
  output is wrong); the counts show `addlocale de` took effect.
