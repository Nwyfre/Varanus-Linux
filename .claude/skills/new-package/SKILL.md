---
name: new-package
description: Scaffold a new Varanus RPM package directory from the project templates, then lint and build it locally. Use when creating any new package (our own varanus-* or an upstream tool Tumbleweed lacks).
argument-hint: "<package-name> [<repo-dir>] [upstream URL]"
model: sonnet
---

# New package

1. **Needed?** `tools/tw-pkg search <name>`. If Tumbleweed ships a usable version, stop and say so.
2. **Scaffold `<dir>/`** (named after the package; ask which OBS subproject only if
   decisions.md doesn't say) from `templates/` next to this file: `<name>.spec` (fill every
   `@PLACEHOLDER@`, delete sections that don't apply), `<name>.changes` (UTC date from
   `date -u '+%a %b %e %H:%M:%S UTC %Y'`, git user), and `_service` only for upstream sources.
   Conventions load automatically from `.claude/rules/`; don't re-read them.
3. **Build:** `tools/check <dir>`, then `tools/local-build <dir>`, then check
   `rpm -qp --requires` / `-qlp` on the result. If the build still fails after 3 fix
   attempts, stop and report the error instead of iterating further.
4. **Wire up:** `obs/packages/<name>.meta.xml`, a README layout row, and a roadmap
   line. Applying the meta happens after the push (the guard asks the user). Add the
   `trigger_services` step to `.obs/workflows.yml` only after the meta is applied: a
   step for a package OBS doesn't have yet makes every push sync return 404.
