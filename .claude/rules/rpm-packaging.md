---
paths:
  - "**/*.spec"
  - "**/*.changes"
  - "**/*-rpmlintrc"
  - "**/baselibs.conf"
---

# RPM packaging (openSUSE conventions)

- Header: the comment block from `.claude/skills/new-package/templates/template.spec`
  (copyright line + `SPDX-License-Identifier`). The spec's own license is MIT; the
  `License:` tag describes the *package contents* as an SPDX expression.
- `%changelog` stays empty. History lives in `<name>.changes`; add entries with
  `tools/tw osc vc` (or by hand in the same format: 67-dash separator, UTC date, `- ` bullets).
  Every functional change gets an entry.
- Prefer macros over literal paths: `%{_distconfdir}` (`/usr/etc`), `%{_sysctldir}`,
  `%{_udevrulesdir}`, `%{_modulesloaddir}`, `%{_unitdir}`, `%{_userunitdir}`,
  `%{_presetdir}`, `%{_tmpfilesdir}`, `%{_sysusersdir}`, `%{_datadir}`, `%{_libexecdir}`.
- Vendor defaults go under `/usr`. Never ship files the admin owns in `/etc`; never
  touch `/etc/zypp/zypp.conf` (`tools/check` fails on it). Exception: software that reads
  only `/etc`, recorded as a decision and marked `# varanus-check: allow-etc <why>`.
- systemd units: `BuildRequires: pkgconfig(systemd)` or `%{?systemd_ordering}`, and
  `%service_add_pre/post` + `%service_del_preun/postun` scriptlets.
- **Recommends are ignored on Varanus** (`solver.onlyRequires = true`). Anything a
  package truly needs must be `Requires:`. `Recommends:` only serves people using our
  packages on stock Tumbleweed. Note why when promoting a Recommends to Requires.
- Config-only packages are `BuildArch: noarch`. 32-bit variants come from `baselibs.conf`.
- A package with code compiled for x86-64-v3 (anything not noarch built in an `x86_64_v3`
  repository) is built as RPM arch `x86_64_v3` and carries `%ifarch %{x86_64}`
  `Requires(pre): varanus-cpu-check` `%endif`, with `#!BuildIgnore: varanus-cpu-check` next
  to it (obs-build puts `Requires(pre)` into the build root). i586 builds use baseline flags
  and don't. Noarch meta packages pull such a package with
  `Requires: (<pkg> if varanus-needs-x86-64-v3-cpu)` plus `Requires: varanus-needs-x86-64-v3-cpu`,
  never a plain `Requires: <pkg>` (decisions.md "CPU check").
  Exception: kernel-cachyos is built as `x86_64` (`obs/kernel.prjconf`, because of
  pesign-obs-integration) but is still pulled only through the marker condition.
- Arch tests in such specs use the macro list: `%ifarch %{x86_64}`, `ExclusiveArch: %{x86_64}`.
  With target `x86_64_v3` a bare `x86_64` doesn't match (`%ifarch` blocks vanish silently,
  `ExclusiveArch` fails the build; docs/research/cpu-check.md "Build settings in the prjconf").
- `%license` for license files, `%doc` for docs. Every installed file appears in `%files`.
- Renames/replacements: `Provides: old = %{version}` + `Obsoletes: old < %{version}`.
- An rpmlint filter (`<name>-rpmlintrc`) needs a comment saying why the warning is wrong.
- Our own packages use the `varanus-` prefix; packaged upstream software keeps its upstream
  name (`ananicy-cpp`). No package name contains "openSUSE".
- Source fetching: `_service` with `obs_scm` in default mode (runs on the OBS source server)
  pinned to a tag, then buildtime `tar` + `recompress`; `Source0: %{name}-%{version}.tar.zst`.
  No tarballs in git. Bump `revision` and `Version:` together (decisions.md "Source delivery").
- Before calling a package done: `tools/check <dir>`, `tools/local-build <dir>`, and
  `rpm -qlp` / `rpm -qp --requires` on the result (the /osc skill shows how).
