---
name: osc
description: Build and inspect Varanus packages and OBS projects - local builds with obs-build, osc commands (results, build logs, meta/prjconf, osc build) run in the Tumbleweed tools container, and first-time osc credential setup. Use for anything touching OBS, osc, obs-build, or building an RPM.
argument-hint: "[what to do, e.g. 'build settings' or 'results Core']"
---

# OBS and building

For OBS semantics (prjconf syntax, service modes, `<scmsync>`, `.obs/workflows.yml`,
tokens), read `obs-reference.md` next to this file before writing OBS config.

All Tumbleweed tooling runs in the tools container through `tools/tw` (the Bash guard
blocks host `osc`/`zypper`/`rpmbuild`). The image rebuilds itself when
`tools/container/Containerfile` changes. `tools/tw --rebuild` refreshes it (do it when
the SessionStart note says it's stale).

## Build a package locally (no OBS account needed)

```bash
tools/check <pkgdir>                 # lint first
tools/local-build <pkgdir>           # obs-build vs current Tumbleweed (+ obs/core.prjconf)
tools/tw rpm -qlp  build-out/<pkg>/<name>-*.noarch.rpm    # files
tools/tw rpm -qp --requires --recommends build-out/<pkg>/<name>-*.rpm
```
- The output names the RPMs and lists rpmlint findings. Full log: `build-out/<pkg>/build.log`.
  On failure read the log's tail and search it for `error:`; don't dump the whole log.
- Fresh root each build. Downloads are cached in the `varanus-buildcache` volume.
- Limitation: standalone obs-build doesn't set `%_repository`, so prjconf blocks
  guarded by `%if "%_repository" == "x86_64_v3"` (our Optflags) don't apply locally.
  Use `osc build` against the project to test optimised builds.
- Toolchain smoke test: `tools/local-build tests/local-build` must yield `varanus-smoke-*.rpm`.
- Install-test a built RPM in a throwaway container:
  `docker run --rm -v "$PWD/build-out/<pkg>:/rpms:ro" opensuse/tumbleweed bash -c 'zypper -n --no-gpg-checks in /rpms/*.noarch.rpm && <verify command>'`

## osc (logged in as `johnny_swingdice`)

Read-only, safe to run any time:
```bash
tools/tw osc results <project> [<package>]
tools/tw osc buildlog <project> <package> <repo> <arch> | tail -100
tools/tw osc ls <project>
tools/tw osc meta prj <project>          # compare with obs/<sub>.meta.xml
tools/tw osc meta prjconf <project>
```
Writes (the guard hook makes the user confirm each one; tell them what it will change):
```bash
tools/tw osc meta prj -F obs/<sub>.meta.xml <project>
tools/tw osc meta prjconf -F obs/<sub>.prjconf <project>
```
Changing project flags (e.g. `<debuginfo>`) in a meta doesn't rebuild anything; OBS only
rebuilds on source or dependency changes. Follow with
`tools/tw osc rebuild <project> [<pkg>]` (a write, asks the user). Verified 2026-12-04.
A prjconf change doesn't rebuild either, not even in projects that path to it. Verified
2026-12-08: after `:Core`'s `Target: x86_64_v3` went live, `:Gaming` showed ananicy-cpp
as published with plain x86_64 RPMs. A job dispatched even seconds before the prjconf
change keeps the old config, too. So after a prjconf change, check each affected
build's `started "build` time in its log against the change time
(`osc api /source/<project>/_project/_history`, last `<time>`). Then rebuild what started
before it, and `osc abortbuild` long builds first.
Working copies go in `osc/` (gitignored, throwaway). Edits always happen in the repo
package dir and get copied over (`rsync -a --delete --exclude=.osc <pkgdir>/ osc/<project>/<pkg>/`).
Package sources reach OBS through per-package scmsync from GitHub (decisions.md
"Source delivery"), so `osc commit` isn't used for packages. After a push, check with
`tools/tw osc results <project> <pkg>`. A new package needs its meta applied once:
`tools/tw osc meta pkg -F obs/packages/<pkg>.meta.xml <project> <pkg>` (asks the user).

### osc build (verified 2026-12-03)
Uses the server's real build config (rpmlint filters, `.changes` → `%changelog`, and
`%_repository`, so prjconf guards apply). Run it from the package dir; no checkout needed:
```bash
cd <pkgdir> && ../tools/tw --build osc build --alternative-project=<project> --local-package \
  --clean --noservice -k /work/build-out/<pkg> <repo> x86_64 <name>.spec
```
- Plain Tumbleweed: `--alternative-project=openSUSE:Factory` with repo `snapshot`.
  Ours: `home:johnny_swingdice:Varanus:<Sub>` with repo `x86_64_v3`.
- osc asks once per project whether to trust its packages. The user persists that by
  running the build once in their own terminal and choosing `1` for
  `openSUSE:Tumbleweed` (it's stored in their oscrc, which Claude must not edit). Until
  then, prefix `echo 2 |` (trust this time). Only do that for `openSUSE:*` and our own
  `home:johnny_swingdice:Varanus*` projects, never `--trust-all-projects`.
- osc drops `_buildconfig-*` / `_buildinfo-*.xml` in the package dir (gitignored).
- In a checkout under `osc/`, the short form works: `osc build <repo> x86_64`.

### SCM sync (verified 2026-12-04 with varanus-settings)
- Applying a package meta with `<scmsync>` syncs right away: OBS cloned the subdir
  within seconds, and `osc ls <project> <pkg>` listed the files plus `_scmsync.obsinfo`
  (the synced commit). Only committed files reach OBS, so gitignored `_buildconfig-*`
  never do. The build was scheduled on its own, with no `osc rebuild` needed.
- Check the outcome: `tools/tw osc results <project> <pkg>`, then
  `osc ls -b <project> <pkg> <repo> x86_64` for binaries and
  `osc buildlog ... | grep -E "E: |W: |badness"` for rpmlint.
- `_scmsync.obsinfo`'s `commit:` is the last commit that touched the subdir, not the
  branch head. A push that doesn't change the subdir produces no new revision, so
  OBS shows no sign of it.
- Push sync (2026-12-04): GitHub webhook 720600209 → `trigger/workflow?id=13358` got
  200 `<status code="ok">` for the ping and for a push. Check deliveries with
  `gh api repos/Nwyfre/Varanus-Linux/hooks/720600209/deliveries --jq '.[]|"\(.event) \(.status_code)"'`.
  Workflow runs are visible in the OBS web UI under the token. `osc api /workflow_runs`
  returns 404.
- Verified 2026-12-04 (push of cf647fc, varanus-settings 0.2.0): `trigger_services` in
  `.obs/workflows.yml` re-syncs scmsync packages. r2 appeared 4 s after the webhook
  delivery and built without manual steps. So after a push, just check
  `osc log <project> <pkg>` (new revision) and `osc results`.

## First-time setup (user action, once)

1. Create an account at https://idp.opensuse.org.
2. In their own terminal (not via Claude; osc prompts for the password):
   `tools/tw osc -A https://api.opensuse.org ls home:<user>`. Done 2026-12-03.
   When osc asks for a credentials manager, pick the config-file option, since the
   container has no keyring. Config lands in `~/.config/osc/oscrc` on the host.
3. Claude never reads `~/.config/osc` (permission deny rule); check success with
   `tools/tw osc whois`.
