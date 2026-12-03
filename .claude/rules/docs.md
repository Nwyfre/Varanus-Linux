---
paths:
  - "docs/**"
  - "README.md"
  - "CLAUDE.md"
  - ".claude/**/*.md"
---

# Docs and Claude config

- Roles: `roadmap.md` = status + Next up; `decisions.md` = settled/open design choices;
  `system-config.md` = planned settings/software; `research/` = verified findings.
  Don't duplicate between them; link instead.
- Decisions: heading, date `(YYYY-MM-DD)`, the choice, a one-line reason, alternatives
  considered. Reversals edit the entry and say what changed and when.
- Research notes: date tested, exact repro command (script in `tests/<topic>/`),
  results table, sources. Only what was verified; label anything inferred.
- Plain, short sentences. Absolute dates, never "yesterday" or "recently".
- CLAUDE.md is loaded every turn: keep it to essentials and pointers. Procedures go in
  skills (`.claude/skills/`), file-type conventions in rules (`.claude/rules/`).
- When a workflow changes, update the skill/rule/hook that encodes it in the same commit.
