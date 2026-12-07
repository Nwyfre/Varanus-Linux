---
name: decide
description: Record, revisit, or reverse a Varanus design decision in docs/decisions.md, checking it against existing decisions and propagating it to the roadmap and rules. Use when the user makes or asks for an architectural choice (installer, OBS layout, CPU targets, packaging policy) or says "let's go with X".
argument-hint: "<decision or open question>"
model: sonnet
---

# Decide

1. **Read `docs/decisions.md`** (Settled and Open). Check for conflicts with settled
   entries and name them explicitly. Don't quietly override a settled decision.
2. **If it's still open,** give the user 2-3 options with concrete trade-offs for this
   project (public OBS limits, x86-64-v3/v4 plans, desktop-agnostic rule, trademark,
   maintenance cost for a small team) and a recommendation. Stop and let them choose.
   Use /experiment first if a fact is unverified.
3. **Write the entry** under `## Settled`: `### <Topic>: <choice> (YYYY-MM-DD)`, then the
   choice, a one-line reason, and the alternatives considered. Remove the item from `## Open`.
   For a reversal, edit the existing entry and add `Changed YYYY-MM-DD: <what and why>`.
4. **Propagate in the same change:**
   - `docs/roadmap.md`: add, remove, or reorder the tasks it implies.
   - `.claude/rules/*.md` or a skill: if it creates a convention Claude must follow
     when editing files.
   - `CLAUDE.md`: only if it's a hard, project-wide rule (one line).
5. Show the user the diff summary (`git diff --stat`) and the new entry.
