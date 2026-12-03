---
name: check
description: Run the Varanus repo linters (secrets, trademark, spec checks, xmllint, shellcheck, actionlint, rpmlint, spec-cleaner) and fix what they report; also re-tests the Claude hook guards. Use before committing, after larger edits, or when asked to lint or validate.
argument-hint: "[paths...]"
---

# Check

1. Run `tools/check` (whole repo) or `tools/check <paths>`. `--host-only` skips the
   container linters for a quick pass.
2. Fix every `ERROR`. Fix warnings too unless there's a reason not to, and then say
   what the reason is. Don't silence a check by weakening `tools/check`. If a check is
   wrong, fix the check and say so.
3. If `.claude/hooks/` changed, run the guard self-test:
   `python3 .claude/hooks/test_guards.py`. It must print `all passed`.
4. Report: files checked, what was fixed, and anything left with its reason.

The same `tools/check --staged` runs as the git pre-commit hook (`.githooks/`, enabled
with `git config core.hooksPath .githooks`). Never bypass it with `--no-verify`.
