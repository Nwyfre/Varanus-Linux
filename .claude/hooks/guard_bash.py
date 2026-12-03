#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""PreToolUse(Bash) guard for Varanus.

deny: build/packaging tools run on the CachyOS host (they belong in tools/tw),
      force pushes, blanket staging (git add -A / commit -a).
ask:  anything that writes to OBS or GitHub, and destructive local git ops.
Everything else falls through to the normal permission flow.
"""
import json
import re
import shlex
import sys

CONTAINER_ONLY = {"osc", "obs-build", "build", "zypper", "rpmbuild", "rpmlint",
                  "spec-cleaner", "kiwi-ng", "kiwi", "quilt", "rpmdev-bumpspec"}
WRAPPERS = {"sudo", "env", "time", "nice", "ionice", "exec", "command", "nohup", "xargs"}

OSC_WRITE = re.compile(
    r"\bosc\s+(?:-\S+\s+)*(commit|ci|checkin|sr|submitreq|submitrequest|createrequest|creq|"
    r"rq|request|review|rdelete|rremove|release|copypac|linkpac|aggregatepac|branch|bco|"
    r"getpac|token|setlinkrev|undelete|wipebinaries|deleterequest|dr|maintainer\s+-[AD]|"
    r"meta\b[^|;&]*\s(-F|--file|-e|--edit|--set|--delete|-a|--add))\b")
GH_WRITE = re.compile(
    r"\bgh\s+(repo\s+(edit|delete|create|rename|archive|fork)|release\s+(create|edit|delete|upload)|"
    r"pr\s+(create|merge|close|edit|comment|review)|issue\s+(create|close|edit|comment|delete)|"
    r"secret|variable|workflow\s+(run|enable|disable)|auth\s|run\s+(rerun|cancel|delete)|"
    r"api\b[^|;&]*\s(-X\s*(POST|PUT|PATCH|DELETE)|--method\s+(POST|PUT|PATCH|DELETE)|-f\s|-F\s|--field|--raw-field|--input))")
DESTRUCTIVE_GIT = re.compile(
    r"\bgit\s+(reset\s+--hard|clean\s+-\w*f|checkout\s+--\s+\.|restore\s+(--\S+\s+)*\.(\s|$)|"
    r"branch\s+-D|stash\s+(drop|clear)|filter-branch|rebase)\b")


def decide(decision: str, reason: str) -> None:
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": decision,
        "permissionDecisionReason": reason}}))
    sys.exit(0)


def segments(cmd: str) -> list[list[str]]:
    """Split into simple commands on ; && || | & and newlines, respecting quotes."""
    lex = shlex.shlex(cmd.replace("\n", " ; "), posix=True, punctuation_chars=";&|")
    lex.whitespace_split = True
    segs, cur = [], []
    try:
        for tok in lex:
            if tok and set(tok) <= set(";&|"):
                segs.append(cur)
                cur = []
            else:
                cur.append(tok)
    except ValueError:  # unbalanced quotes: fall back to whitespace split
        return [cmd.split()]
    segs.append(cur)
    return [s for s in segs if s]


def head(seg: list[str]) -> tuple[str, list[str]]:
    i = 0
    while i < len(seg) and (re.match(r"^\w+=", seg[i]) or seg[i] in WRAPPERS or
                           (i > 0 and seg[i - 1] in WRAPPERS and seg[i].startswith("-"))):
        i += 1
    if i >= len(seg):
        return "", []
    return seg[i].rsplit("/", 1)[-1], seg[i + 1:]


def main() -> None:
    data = json.load(sys.stdin)
    cmd = data.get("tool_input", {}).get("command", "")
    if not cmd:
        return

    for seg in segments(cmd):
        name, args = head(seg)
        if name in {"tw", "docker", "podman"}:
            continue  # inner commands run in a container; write-checks below still apply
        if name in CONTAINER_ONLY:
            decide("deny", f"`{name}` must run in the Tumbleweed tools container so results "
                           f"match OBS: use `tools/tw {name} ...` (see the /osc skill).")
        if name == "git" and args:
            sub, rest = args[0], args[1:]
            if sub == "push" and any(a in {"-f", "--force", "--force-with-lease"} or a.startswith(("+", "--force"))
                                     for a in rest):
                decide("deny", "Force-push is not allowed from Claude. Ask the user to do it if truly needed.")
            if sub == "add" and any(a in {"-A", "--all", ".", ":/", "-u", "--update"} for a in rest):
                decide("deny", "Stage files by name (git add <paths>), not wholesale, so nothing "
                               "unrelated, generated or secret gets committed.")
            if sub == "commit" and any(re.fullmatch(r"-[a-zA-Z]*a[a-zA-Z]*", a) or a == "--all" for a in rest):
                decide("deny", "Don't use git commit -a; stage files by name first.")

    if OSC_WRITE.search(cmd):
        decide("ask", "This writes to build.opensuse.org (public, visible to others). Confirm with the user.")
    if GH_WRITE.search(cmd):
        decide("ask", "This changes state on GitHub. Confirm with the user.")
    if DESTRUCTIVE_GIT.search(cmd):
        decide("ask", "Destructive or history-rewriting git operation. Confirm with the user.")


if __name__ == "__main__":
    main()
