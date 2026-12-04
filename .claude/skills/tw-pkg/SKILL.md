---
name: tw-pkg
description: Look up what current Tumbleweed ships - package versions, Requires/Recommends, providers of a library or file, file lists, reverse dependencies, dry-run install plans. Use when verifying items in docs/system-config.md, auditing Recommends, checking whether Tumbleweed already packages something, or finding where a package puts its vendor config.
argument-hint: "<info|search|provides|files|rdeps|plan> <names...>"
---

# Tumbleweed package lookup

`tools/tw-pkg <command> <args...>` (runs zypper in the tools container against live
Tumbleweed; metadata is cached, ~10 s per call):

| Command | Answers |
|---|---|
| `info PKG...` | version, repo, Requires, Recommends, Supplements, Provides |
| `search TERM` | is it packaged, under which name, which versions |
| `provides CAP` | who provides `libfoo.so.1()(64bit)`, `/usr/bin/foo`, `perl(Foo)` |
| `files PKG...` | where it installs things (downloads the RPM) |
| `rdeps PKG` | what Requires / Recommends it |
| `plan PKG... \| ./foo.rpm` | dry-run solve: what installs on Varanus (Requires only), and what stock TW would add via Recommends |

- **Recommends audit:** Varanus ignores Recommends. For each gaming package, run
  `info` and decide per Recommends whether it's truly needed (then `varanus-base` or
  the gaming meta-package Requires it). `plan` shows the whole transitive set at once.
  Record the outcome in `docs/system-config.md`.
- **Check a built package:** `plan build-out/<pkg>/*.x86_64.rpm` (paths are relative to
  where you call it) confirms our own `Requires:` pull everything in with Recommends off.
- 32-bit: Tumbleweed names them `<pkg>-32bit`, e.g. `libvulkan1-32bit`.
- Packages outside the main repo (Packman, NVIDIA) aren't visible here, by design.
- Quote the version and date when you cite results in docs, since Tumbleweed moves daily.
