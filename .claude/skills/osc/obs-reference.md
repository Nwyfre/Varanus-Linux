# OBS reference (distilled for Varanus)

Source: OBS User Guide PDF, build dated 2026-11-20, 324 pages,
https://openbuildservice.org/files/manuals/obs-user-guide.pdf. Page numbers below are
the guide's printed page numbers. For anything not covered here, fetch the PDF into a
scratch dir, `pdftotext -layout`, and grep it. Don't load the whole thing.

## Build config / prjconf (ch. 4, p. 37-53)
- Syntax is `Keyword: args`, parsed with rpm-style `%if` / `%ifarch` conditionals.
  Most keywords **add** (multiple `BuildFlags:` lines are fine). `!arg` removes an entry.
- Repository guard: `%if "%_repository" == "x86_64_v3"` … `%endif` (p. 52). `%_repository`
  is also exported to the build root, so specs can test it. Each path project's prjconf is
  evaluated with that project's own repository name (`### from <project>` then
  `%define _repository <its repo>` in `osc api /build/<prj>/<repo>/_buildconfig`), so a
  guard in `:Core` matches in every repository that paths to `:Core` `x86_64_v3`, whatever
  that repository is called (seen 2026-12-09). To undo a setting, override it in the
  later prjconf (e.g. `Target:`).
- `%_is_this_project` / `%_is_in_project` guard lines so they don't leak into projects
  that build against ours (p. 51). Use them instead of hard-coding `%_project`.
- `OptFlags: <arch> <flags>` feeds rpmrc. It only affects specs that use `%{optflags}` /
  `$RPM_OPT_FLAGS` (p. 43). Packages with their own flags need per-package handling.
  Verified in obs-build's `Build.pm`/`queryconfig` (2026-12-03): entries are keyed per arch,
  so a later `Optflags: x86_64 …` **replaces** Factory's x86_64 entry (repeat
  `-fcf-protection`), and the `Optflags: *` line is appended to every arch.
- Server's merged config for a repo (no checkout needed):
  `tools/tw osc api /build/<project>/<repo>/_buildconfig`, then resolve it with
  `/usr/lib/build/queryconfig --dist <file> --archpath x86_64 optflags`.
- `Macros:` … `:Macros` exports rpm macros to specs/build root. The block is verbatim:
  put `%if` conditions **outside** it, and close it with `:Macros` when inside a
  conditional. `%define` lines only apply while parsing the config itself (p. 49-50).
- `DistMacro:` makes a package-defined macro visible to the dependency resolver
  without overriding it at build time.
- See the merged result: `tools/tw osc buildconfig <repo> <arch>` in a checkout.
- With scmsync for a whole project, the prjconf lives in git as `_config` (p. 37, 236).

## Source services (ch. 7, p. 67-72)
| Mode | Server | Local | Result |
|---|---|---|---|
| default | after each commit | before local build | `_service:` prefixed files |
| trylocal | yes | yes | merged into commit |
| localonly | no | yes | merged into commit |
| serveronly | yes | no | `_service:` prefixed |
| buildtime | in each build | in each build | in the SRPM only; service becomes a BuildRequires |
| manual / disabled | no | only on explicit `osc service manualrun` | committed as normal files |
- **build.opensuse.org workers have no network.** `buildtime` services that download
  will fail there (p. 69). Fetch sources in `manual` mode or via the SCM bridge.
- Webhook to re-run a package's services on push: GitHub webhook payload URL
  `https://build.opensuse.org/trigger/webhook?id=<TOKEN_ID>`, with the token string as
  the secret (p. 72). Prefer package-scoped tokens over wildcard ones.

## SCM bridge: build straight from git (ch. 28, p. 235-238)
- Package meta: `<scmsync>https://github.com/OWNER/REPO?subdir=DIR#BRANCH_OR_REV</scmsync>`.
  OBS clones the repo; build descriptions must sit at the top of the (sub)dir.
- Project meta can scmsync a whole repo: each top-level dir is a package, or list
  them in a `_manifest` (YAML `packages:` / `subdirectories:`), with `_config` as prjconf.
  Whole-project scmsync is "even more limited" than per-package.
- URL params: `subdir=`, `onlybuild=PKG` (repeatable), `keepmeta=1` (keep git history),
  `lfs=0`, `arch=`. `#rev` pins a branch, tag or commit.
- Limits: no `_link` source merging, and submit/release requests need explicit targets.
  OBS must be told about pushes: use a per-repo webhook (ch. 7.6) or a global bridge
  (Gitea only).
- Large upstream tarballs: git LFS or "remote assets" (pbuild docs). For RPMs, the
  guide suggests building the tarball at build time with buildtime services.
- The repo must be **public** for build.opensuse.org to clone it.

## SCM/CI workflows: `.obs/workflows.yml` (ch. 8, p. 73-111)
- Tokens: a GitHub token for OBS (fine-grained: Contents read, Commit statuses
  read+write), plus an OBS workflow token: `osc token --create --operation workflow
  --scm-token <github-token>` (user action; never commit or echo either).
- The GitHub webhook points at OBS. OBS reads `.obs/workflows.yml` from the target branch.
- Steps: `branch_package`, `link_package`, `configure_repositories`, `rebuild_package`,
  `set_flags`, `trigger_services`, `submit_request`.
  Filters: `event: push|pull_request|tag_push`, `branches: only/ignore`, labels.
- PR test builds: `branch_package` (copies the source project's repos) or `link_package`
  plus `configure_repositories`. Results come back as GitHub commit statuses. Branched
  PR packages are deleted when the PR closes (p. 102-104).
- Keep a branch building on every push: `trigger_services` with `event: push`, plus a
  tar_scm/obs_scm `_service` (p. 104). obs_scm uses the PR's sources automatically.
- Tumbleweed repo path used in the guide's example: project `openSUSE:Factory`,
  repository `snapshot` (p. 103).
- Troubleshooting: p. 108-111 (SCM→OBS, workflow, OBS→SCM failures).

## Other chapters worth knowing
- **Version tracking (ch. 13, p. 140):** set the project's Anitya distribution and OBS
  shows upstream versions from release-monitoring.org and notifies maintainers. This
  complements, but doesn't replace, the kernel auto-bump Action.
- **Build constraints (ch. 36, p. 270-283):** `_constraints` syntax; check with
  `osc checkconstraints`. Read it before writing kernel-cachyos/_constraints.
- **Multibuild (ch. 32, p. 250):** several flavors from one spec (`_multibuild`).
- **Authorization/tokens (ch. 38, p. 285):** token types and scopes.
- **QA hooks (ch. 39, p. 288):** source, build-time and workflow checks.
- **SLSA provenance / SBOM (ch. 27, p. 233-234).**
- Chapter 21, "Building Kernel Modules" (p. 207), is an empty placeholder in this version.
