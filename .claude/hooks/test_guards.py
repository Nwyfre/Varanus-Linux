#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Self-test for the PreToolUse guards and the context watcher. Run: python3 .claude/hooks/test_guards.py"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]

BASH = [  # (command, expected decision; "-" = no decision, normal permission flow)
    ("osc results home:x", "deny"),
    ("tools/tw osc results home:x", "-"),
    ("tools/tw osc commit -m foo", "ask"),
    ("tools/tw bash -c 'cd osc/x && osc ci -m y'", "ask"),
    ("tools/tw osc meta prj home:x:Varanus -F obs/core.meta.xml", "ask"),
    ("tools/tw osc meta prj home:x:Varanus", "-"),
    ("tools/tw osc token --create --operation workflow", "ask"),
    ("sudo zypper in foo", "deny"),
    ("FOO=1 rpmbuild -ba x.spec", "deny"),
    ("grep -r osc docs/ | head", "-"),
    ('echo "osc build" > /dev/null', "-"),
    ("docker run --rm opensuse/tumbleweed zypper se foo", "-"),
    ("npm run build", "-"),
    ("git push origin HEAD", "-"),
    ("git push --force origin main", "deny"),
    ("git push origin +main", "deny"),
    ("git add -A", "deny"),
    ("git add .", "deny"),
    ("git add docs/roadmap.md CLAUDE.md", "-"),
    ("git commit -am wip", "deny"),
    ('git commit -m "add -a flag"', "-"),
    ("git commit --amend --no-edit", "-"),
    ("git reset --hard HEAD~1", "ask"),
    ("gh repo edit --visibility public", "ask"),
    ("gh api repos/Nwyfre/Varanus-Linux", "-"),
    ("gh api -X PATCH repos/x -f private=false", "ask"),
    ("gh pr view 3", "-"),
    ("ls; git status && tools/check", "-"),
]
FILES = [
    ("osc/home:x/pkg/foo.spec", "deny"),
    (".git/config", "deny"),
    ("/etc/sysctl.conf", "deny"),
    ("LICENSE", "ask"),
    ("docs/roadmap.md", "-"),
    ("settings/varanus-settings.spec", "-"),
]


def run(hook: str, tool_input: dict) -> str:
    r = subprocess.run([sys.executable, str(HERE / hook)], input=json.dumps({"tool_input": tool_input}),
                       capture_output=True, text=True, env={"CLAUDE_PROJECT_DIR": str(REPO), "PATH": "/usr/bin:/bin"})
    out = r.stdout.strip()
    return json.loads(out)["hookSpecificOutput"]["permissionDecision"] if out else "-"


fails = 0
for cmd, want in BASH:
    got = run("guard_bash.py", {"command": cmd})
    if got != want:
        fails += 1
        print(f"FAIL bash  {cmd!r}: got {got}, want {want}")
for path, want in FILES:
    full = path if path.startswith("/") else str(REPO / path)
    got = run("guard_files.py", {"file_path": full})
    if got != want:
        fails += 1
        print(f"FAIL file  {path!r}: got {got}, want {want}")

# context_watch.py: (context tokens, tool_name, skill, expected: "-" silent, "warn", "limit")
CONTEXT = [
    (50000, "Bash", "", "-"),
    (185000, "Bash", "", "warn"),
    (186000, "Bash", "", "-"),        # warn fires once
    (201000, "Bash", "", "limit"),
    (205000, "Read", "", "-"),        # limit repeats only every 15k
    (217000, "Read", "", "limit"),
    (218000, "Skill", "handoff", "-"),  # handoff started: quiet from now on
    (240000, "Bash", "", "-"),
]


def run_context(tmp: Path, tokens: int, tool: str, skill: str) -> str:
    transcript = tmp / "t.jsonl"
    usage = {"input_tokens": 5, "cache_read_input_tokens": tokens - 1005, "cache_creation_input_tokens": 1000}
    lines = [{"type": "assistant", "message": {"usage": usage}},
             {"type": "assistant", "isSidechain": True, "message": {"usage": {"input_tokens": 999999}}},
             {"type": "user", "message": {"content": "x"}}]
    transcript.write_text("\n".join(json.dumps(x) for x in lines) + "\n")
    data = {"hook_event_name": "PostToolUse", "session_id": "test", "transcript_path": str(transcript),
            "tool_name": tool, "tool_input": {"skill": skill} if skill else {}}
    r = subprocess.run([sys.executable, str(HERE / "context_watch.py")], input=json.dumps(data),
                       capture_output=True, text=True, env={"TMPDIR": str(tmp), "PATH": "/usr/bin:/bin"})
    out = r.stdout.strip()
    if not out:
        return "-"
    return "limit" if "CONTEXT LIMIT" in json.loads(out)["hookSpecificOutput"]["additionalContext"] else "warn"


with tempfile.TemporaryDirectory() as d:
    for tokens, tool, skill, want in CONTEXT:
        got = run_context(Path(d), tokens, tool, skill)
        if got != want:
            fails += 1
            print(f"FAIL ctx   {tokens} {tool} {skill}: got {got}, want {want}")
print("all passed" if not fails else f"{fails} failure(s)")
sys.exit(1 if fails else 0)
