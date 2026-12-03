#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""PostToolUse(Edit|Write) hook: lint the file just written with tools/check.
Errors are fed back to Claude (exit 2); warnings arrive as additional context."""
import json
import os
import subprocess
import sys
from pathlib import Path

repo = Path(os.environ.get("CLAUDE_PROJECT_DIR", Path(__file__).resolve().parents[2])).resolve()
data = json.load(sys.stdin)
raw = data.get("tool_input", {}).get("file_path")
if not raw:
    sys.exit(0)
p = Path(raw).resolve()
if not p.is_file() or not p.is_relative_to(repo) or p.relative_to(repo).parts[0] in {"osc", ".git", "build-out"}:
    sys.exit(0)

r = subprocess.run([str(repo / "tools/check"), str(p)], cwd=repo, capture_output=True, text=True, timeout=120)
lines = [l for l in r.stdout.splitlines() if not l.startswith("check: ")]
if r.returncode:
    print("tools/check found problems in the file you just wrote; fix them:\n" + "\n".join(lines), file=sys.stderr)
    sys.exit(2)
if lines:
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PostToolUse",
        "additionalContext": "tools/check warnings (fix unless there's a reason not to):\n" + "\n".join(lines)}}))
