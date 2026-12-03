#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""PreToolUse(Edit|Write|NotebookEdit) guard for Varanus.

deny: edits inside osc/ (throwaway working copies; this repo is the source of
      truth) and .git/; host system files under /etc or /usr.
ask:  LICENSE / TRADEMARKS.md (legal text).
"""
import json
import os
import sys
from pathlib import Path

repo = Path(os.environ.get("CLAUDE_PROJECT_DIR", Path(__file__).resolve().parents[2])).resolve()


def decide(decision: str, reason: str) -> None:
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": decision,
        "permissionDecisionReason": reason}}))
    sys.exit(0)


data = json.load(sys.stdin)
ti = data.get("tool_input", {})
raw = ti.get("file_path") or ti.get("notebook_path")
if not raw:
    sys.exit(0)
p = Path(raw).resolve()

if p.is_relative_to(Path("/etc")) or p.is_relative_to(Path("/usr")):
    decide("deny", "Don't modify the CachyOS host's system files. Varanus config belongs in this "
                   "repo (e.g. settings/) and is tested in the tools container.")
if p.is_relative_to(repo):
    rel = p.relative_to(repo).as_posix()
    if rel.startswith("osc/"):
        decide("deny", "osc/ holds throwaway osc working copies. Edit the package in the repo "
                       "(e.g. settings/, kernel-cachyos/) and sync it into osc/ per the /osc skill.")
    if rel.startswith(".git/"):
        decide("deny", "Don't edit .git/ directly; use git commands.")
    if rel in {"LICENSE", "TRADEMARKS.md"}:
        decide("ask", f"{rel} is legal text. Confirm the change with the user.")
