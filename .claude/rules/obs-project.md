---
paths:
  - "obs/**"
  - "**/_service"
  - "**/_constraints"
  - "**/_link"
  - "**/_multibuild"
  - "**/_aggregate"
  - ".obs/**"
---

# OBS project files

- `obs/` is the source of truth for project config: `obs/<subproject>.meta.xml` (project
  meta) and `obs/<subproject>.prjconf`. Apply with
  `tools/tw osc meta prj -F obs/<sub>.meta.xml <project>` / `osc meta prjconf -F ...`.
  Those writes go to the public server, so the guard hook asks the user first. Never
  edit meta on the web UI or via `osc meta -e` without mirroring it back here.
- Only ever write to `home:<user>:Varanus*` projects. Read-only access to `openSUSE:*`.
- Repository names describe the CPU target: `x86_64_v3` now; `x86_64_v4`, `znver4` later.
  Scope optimisation flags in prjconf with `%if "%_repository" == "x86_64_v3"` so new
  targets mean new repositories, not restructuring. i586 keeps baseline flags.
- CPU-target Optflags live only in `obs/core.prjconf` (no `%_is_this_project` guard).
  Every other subproject's repository lists `home:johnny_swingdice:Varanus:Core` (same
  repository name) in its `<path>`, before `openSUSE:Factory/snapshot`, to inherit them.
  Don't copy Optflags into other prjconfs (decisions.md "CPU-target flags").
- The RPM-arch settings (`Target: x86_64_v3-linux` etc.) also come from `obs/core.prjconf`.
  The only override is `obs/kernel.prjconf` (`Target: x86_64-linux`, Secure Boot signing;
  decisions.md "CPU check").
- Every prjconf macro or flag gets a comment: what it does and why we need it.
- Nothing patent-encumbered or non-redistributable on public OBS (codecs, NVIDIA blob).
- XML must be well-formed (`tools/check` runs xmllint).
- `_constraints` for heavy packages (kernel): ask for disk/memory, don't pin workers.
- `_link`s to openSUSE:Factory in `:Optimized` are curated. Each needs a reason (in
  `docs/` or the link's commit message) for why rebuilding it for v3 pays off.
- OBS semantics (prjconf syntax, `%_repository`, `Macros:` blocks, service modes, scmsync,
  workflows) are in `.claude/skills/osc/obs-reference.md`. Read it before writing OBS
  config. build.opensuse.org workers have no network, so never use download services in
  `buildtime` mode.
- Package meta: `obs/packages/<pkg>.meta.xml` with
  `<scmsync>https://github.com/Nwyfre/Varanus-Linux?subdir=<dir>#main</scmsync>`
  (decision "Source delivery"). Package sources are never `osc commit`ted. The build
  description must sit at the top of `<dir>`.
- Every scmsync package also gets a `trigger_services` step in `.obs/workflows.yml`, or
  pushes won't reach OBS. Add the step only once the package exists on OBS (meta
  applied). A step naming a missing package makes the whole workflow return 404, and
  then no package syncs (seen 2026-12-08).
