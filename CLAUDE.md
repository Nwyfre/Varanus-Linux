# Varanus Linux

Gaming/performance distro based on openSUSE Tumbleweed, built on public OBS
(build.opensuse.org). Targets x86-64-v3 and KDE Plasma first; v4/znver4 and
COSMIC/other desktops come later, so keep things target- and desktop-agnostic.

## Where things are
- Session start: the SessionStart hook injects the roadmap's **Next up**, git state and
  tool status. Read `docs/roadmap.md` in full only when planning.
- `docs/decisions.md`: architecture, settled and open. Read it before proposing
  architectural changes; record new ones with /decide.
- `docs/system-config.md`: planned settings and software. `docs/research/`: verified findings.
- `README.md`: repo layout. `.claude/rules/`: per-area conventions, which load
  automatically when you touch matching files.

## Hard rules
- This repo is the source of truth. `osc/` holds throwaway osc working copies (gitignored).
- Tumbleweed tooling (osc, obs-build, zypper, rpm*, kiwi) runs in the tools container
  via `tools/tw`, never on the CachyOS host. Hooks enforce this.
- zypp config: ship a vendor drop-in under `/usr/etc/zypp/zypp.conf.d/`; never edit `/etc/zypp/zypp.conf`.
- The name must not use "openSUSE" (trademark). Nothing patent-encumbered or
  non-redistributable may be built on public OBS.
- Recommends are off on Varanus (`solver.onlyRequires`). What a package needs must be `Requires:`.
- Verify Tumbleweed behaviour before relying on it (/experiment, /tw-pkg); label
  anything unverified.
- Writes to OBS or GitHub, legal files, and destructive git need the user's OK (hooks ask).

## Tools and skills
- `tools/check [paths]` lints everything; it also runs after each edit and as the
  pre-commit hook. `tools/local-build <dir>` builds an RPM with obs-build. `tools/tw-pkg`
  queries Tumbleweed. `tools/tw <cmd>` runs a command in the tools container.
- Skills: /osc (OBS, osc, building; `obs-reference.md` has the OBS manual distilled),
  /new-package, /experiment, /tw-pkg, /decide, /check, /handoff (end of session).
- Agent: `package-reviewer` gives an independent package review on request.
- Personal, uncommitted notes go in `CLAUDE.local.md` (gitignored).
