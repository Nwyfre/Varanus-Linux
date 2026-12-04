---
name: new-package
description: Scaffold a new Varanus RPM package directory (spec, .changes, optional _service) from the project templates, then lint and build it locally. Use when creating any new package such as varanus-settings, varanus-base, or a gaming tool Tumbleweed lacks.
argument-hint: "<package-name> [<repo-dir>] [upstream URL]"
---

# New package

1. **Check it's needed.** `tools/tw-pkg search <name>` and `tools/tw-pkg info <name>`.
   If Tumbleweed already ships it at a usable version, we don't package it. If it's only
   outdated, say so and ask whether to link/branch or package it ourselves.
2. **Pick the directory.** Our own packages use the layout dirs from README.md
   (`settings/`, `base/`, `kernel-cachyos/`, …). New ones go in a dir named after the
   package and are added to the README layout table. Ask if unsure which OBS
   subproject (`:Core`, `:Gaming`, …, see decisions.md) it belongs to.
3. **Copy the templates** from `templates/` next to this file:
   - `template.spec` → `<dir>/<name>.spec`, filling every `@PLACEHOLDER@`.
   - `template.changes` → `<dir>/<name>.changes`, with the current UTC date
     (`date -u '+%a %b %e %H:%M:%S UTC %Y'`) and git user name/email.
   - For upstream tarballs, also `template._service` → `<dir>/_service`.
   Delete template sections that don't apply instead of leaving them empty.
4. **Follow `.claude/rules/rpm-packaging.md`** (it loads when you edit the spec). In short:
   SPDX `License:`, macros not literal paths, vendor files under `/usr`, Requires
   not Recommends for anything needed.
5. **Verify:** `tools/check <dir>`, then `tools/local-build <dir>`, then inspect the files
   and requires (see the /osc skill). Fix rpmlint errors; justify any warning you keep.
6. **Wire up OBS:** write `obs/packages/<name>.meta.xml` (scmsync, see
   `.claude/rules/obs-project.md`) and add a `trigger_services` step for the package to
   `.obs/workflows.yml`. After the dir is pushed, apply the meta once (the /osc skill
   has the command; the guard asks the user).
7. **Record:** tick or add the roadmap item, and update `docs/system-config.md` if the
   package changes the planned software list.
