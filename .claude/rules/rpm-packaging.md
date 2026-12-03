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
  touch `/etc/zypp/zypp.conf` (`tools/check` fails on it).
- systemd units: `BuildRequires: pkgconfig(systemd)` or `%{?systemd_ordering}`, and
  `%service_add_pre/post` + `%service_del_preun/postun` scriptlets.
- **Recommends are ignored on Varanus** (`solver.onlyRequires = true`). Anything a
  package truly needs must be `Requires:`. `Recommends:` only serves people using our
  packages on stock Tumbleweed. Note why when promoting a Recommends to Requires.
- Config-only packages are `BuildArch: noarch`. 32-bit variants come from `baselibs.conf`.
- `%license` for license files, `%doc` for docs. Every installed file appears in `%files`.
- Renames/replacements: `Provides: old = %{version}` + `Obsoletes: old < %{version}`.
- An rpmlint filter (`<name>-rpmlintrc`) needs a comment saying why the warning is wrong.
- Package names use the `varanus-` prefix and never contain "openSUSE".
- Source fetching: `_service` with `mode="manual"`, run with `tools/tw osc service manualrun`,
  generated tarballs committed via osc (not to git unless small). Pin versions.
- Before calling a package done: `tools/check <dir>`, `tools/local-build <dir>`, and
  `rpm -qlp` / `rpm -qp --requires` on the result (the /osc skill shows how).
