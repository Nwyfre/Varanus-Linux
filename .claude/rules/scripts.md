---
paths:
  - "**/*.sh"
  - "tools/**"
  - "tests/**"
  - ".githooks/**"
  - ".claude/hooks/**"
---

# Scripts, tools and tests

- Bash for shell (`#!/bin/bash`), Python 3 stdlib only for anything parsing JSON or
  needing structure (the host has no jq). SPDX header on line 2.
- `tools/` scripts use `set -euo pipefail` and are shellcheck-clean. Tests may skip `-e`
  when they deliberately probe failures.
- Anything that needs Tumbleweed tooling (osc, zypper, rpm, obs-build, kiwi) runs in
  the container via `tools/tw`. Experiments that mutate a system use a throwaway
  `docker run --rm opensuse/tumbleweed` (see the /experiment skill).
- Tests live in `tests/<topic>/` with a one-line run command in the matching
  `docs/research/` note or a header comment.
- Hooks (`.claude/hooks/`) must be fast, fail open on unexpected input, and never print
  secrets. Re-run the hook test table in the /check skill after changing a guard.
