#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""PostToolUse / UserPromptSubmit hook: watch the context size and trigger /handoff.

Context size = the last main-session API call's input tokens (uncached + cache read +
cache write), read from the transcript. At WARN Claude is told to wrap up the current
step; at LIMIT to stop, tell the user and run /handoff. Each level fires once, the limit
repeats every REPEAT tokens, and everything goes quiet once the handoff skill has started.
LIMIT can be overridden with VARANUS_HANDOFF_TOKENS (WARN is 90% of it)."""
import json
import os
import sys
import tempfile
from pathlib import Path

LIMIT = int(os.environ.get("VARANUS_HANDOFF_TOKENS", "200000"))
WARN = LIMIT * 9 // 10
REPEAT = 15000
TAIL = 4 * 1024 * 1024  # bytes of transcript to scan for the last usage record


def context_tokens(transcript: Path) -> int:
    with transcript.open("rb") as f:
        f.seek(0, os.SEEK_END)
        f.seek(max(0, f.tell() - TAIL))
        lines = f.read().splitlines()
    for raw in reversed(lines):
        if b'"usage"' not in raw:
            continue
        try:
            e = json.loads(raw)
        except ValueError:
            continue
        m = e.get("message")
        if e.get("type") != "assistant" or e.get("isSidechain") or not isinstance(m, dict):
            continue
        u = m.get("usage") or {}
        total = sum(u.get(k) or 0 for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
        if total:
            return total
    return 0


def main() -> None:
    data = json.load(sys.stdin)
    event = data.get("hook_event_name", "PostToolUse")
    sid = "".join(c for c in str(data.get("session_id", "none")) if c.isalnum() or c == "-") or "none"
    state_file = Path(tempfile.gettempdir()) / "varanus-context-watch" / f"{sid}.json"
    try:
        state = json.loads(state_file.read_text())
    except (OSError, ValueError):
        state = {}

    def save() -> None:
        state_file.parent.mkdir(parents=True, exist_ok=True)
        state_file.write_text(json.dumps(state))

    if data.get("tool_name") == "Skill" and str(data.get("tool_input", {}).get("skill", "")).lstrip("/") == "handoff":
        state["handoff"] = True
        save()
    if state.get("handoff"):
        return

    try:
        tokens = context_tokens(Path(data["transcript_path"]))
    except (KeyError, OSError):
        return

    if tokens >= LIMIT:
        if tokens < state.get("limit_at", 0) + REPEAT:
            return
        state["limit_at"] = tokens
        msg = (f"CONTEXT LIMIT: the context is at about {tokens // 1000}k tokens (limit {LIMIT // 1000}k). "
               "Stop starting new work now. Bring what you are doing to a clean, consistent stopping point "
               "(no half-written files), tell the user you are about to do a handoff because the context "
               "limit was reached, then run the /handoff skill.")
    elif tokens >= WARN:
        if state.get("warned"):
            return
        state["warned"] = True
        msg = (f"Context is at about {tokens // 1000}k tokens; handoff is due at {LIMIT // 1000}k. "
               "Finish the current step, but do not start a new large task; plan for a handoff soon.")
    else:
        if state.get("warned") or state.get("limit_at"):  # context shrank (compaction): re-arm
            state.clear()
            save()
        return
    save()
    print(json.dumps({"hookSpecificOutput": {"hookEventName": event, "additionalContext": msg}}))


if __name__ == "__main__":
    try:
        main()
    except Exception:  # fail open: a broken watcher must never block work
        pass
