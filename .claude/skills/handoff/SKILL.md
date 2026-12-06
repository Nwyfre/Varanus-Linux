---
name: handoff
description: End-of-session handoff for Varanus Linux. Updates docs/roadmap.md (and decisions/research docs when needed) so the next session can resume with no context from this one, then commits and pushes. Use when the user runs /handoff or says they're wrapping up or ending the session.
model: sonnet
---

# Handoff

Goal: a fresh session that reads only `CLAUDE.md` and `docs/roadmap.md` can pick up
exactly where this one stopped. Be token-frugal. Don't reread docs you already
have in context, and use `--stat` instead of full diffs.

## Steps

1. **See what changed.** Run `git status --short` and `git diff --stat`, plus
   `git log --oneline origin/main..HEAD` for any unpushed commits.

2. **Update `docs/roadmap.md`** (always):
   - Check off completed items. Add newly discovered tasks under the right phase.
   - Rewrite **Next up** as 1–3 concrete next actions. Mark user-only actions (user action).
   - If work stopped mid-task, add a single `> In progress:` line under Next up:
     what's done, what's left, and any non-obvious state (e.g. "OBS build of X failing
     at step Y, log excerpt in docs/research/…"). Remove it when the work is finished.

3. **Update other docs only if this session warrants it:**
   - A design choice was made or reversed → `docs/decisions.md`, with a date and a one-line reason.
   - Something was verified by experiment or research → a short note in
     `docs/research/<topic>.md`, plus a way to reproduce it (script in `tests/` if there is one).
   - A durable convention emerged → put it where it loads only when needed: file-type
     conventions in `.claude/rules/<area>.md`, procedures in a skill, and only hard
     project-wide rules as one line in `CLAUDE.md` (loaded every turn).
   - A workflow changed (tools/, hooks, skills) → update the skill/rule that
     describes it in the same commit.
   - Never record secrets, tokens, or passwords anywhere.

4. **Check.** Run `tools/check` on the changed files and fix errors. If
   `.claude/hooks/` changed, `python3 .claude/hooks/test_guards.py` must pass.

5. **Commit.** Stage only the session's relevant files by name (no `git add -A`).
   Check that nothing secret or generated is staged (`osc/` is gitignored).
   Write a conventional message (`feat:`, `fix:`, `docs:`, `chore:` …) describing what
   changed and why. End it with the attribution trailer required by the current
   environment, if there is one. Split unrelated changes into separate commits.

6. **Push.** Run `git push origin HEAD`. If the push fails (auth, rejected), report it.
   Don't force-push.

7. **Report to the user** in at most 5 lines: what was finished, what's next (from
   Next up), and anything that needs their action. Suggest `/clear` or a new
   session before the next task.
