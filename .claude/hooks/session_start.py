#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""SessionStart hook: inject the roadmap's "Next up" plus repo/tooling state, so a
fresh (or compacted) session knows where to resume without reading docs first."""
import datetime
import os
import re
import subprocess
from pathlib import Path

repo = Path(os.environ.get("CLAUDE_PROJECT_DIR", Path(__file__).resolve().parents[2]))


def run(*cmd: str) -> str:
    r = subprocess.run(cmd, cwd=repo, capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


out = ["# Varanus session context (from .claude/hooks/session_start.py)"]

branch = run("git", "branch", "--show-current") or "(detached)"
dirty = len(run("git", "status", "--porcelain").splitlines())
unpushed = run("git", "rev-list", "--count", "@{u}..HEAD") or "?"
out.append(f"git: branch {branch}, {dirty} uncommitted path(s), {unpushed} unpushed commit(s)")

roadmap = repo / "docs/roadmap.md"
if roadmap.exists():
    m = re.search(r"^## Next up\n(.*?)(?=^## )", roadmap.read_text(), re.M | re.S)
    if m:
        out.append("\n## Next up (docs/roadmap.md)\n" + m.group(1).strip())

created = run("docker", "image", "inspect", "-f", "{{.Created}}", "varanus-tw:latest")
if created:
    age = (datetime.datetime.now(datetime.timezone.utc)
           - datetime.datetime.fromisoformat(created[:19] + "+00:00")).days
    note = " (stale: run tools/tw --rebuild)" if age >= 7 else ""
    out.append(f"\ntools image varanus-tw: {age}d old{note}")
else:
    out.append("\ntools image varanus-tw: not built (first tools/tw call builds it)")

oscrc = Path.home() / ".config/osc/oscrc"
out.append("osc auth: " + ("configured" if oscrc.exists() else "not set up yet (see /osc skill, 'First-time setup')"))

print("\n".join(out))
