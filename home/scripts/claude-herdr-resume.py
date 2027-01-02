"""Claude Code hook: tell herdr-core how to bring this session back after a reboot.

herdr-core restarts a kept terminal's program only if that program reported a
resume command over OSC 7577 (signed with the terminal's OSC7577_TOKEN). Claude
Code doesn't, so its panes came back as bare shells. This reports for it, on
SessionStart and on every prompt, which also follows /clear and /resume.
Drop this once https://github.com/herdrdev/herdr-core/issues/510 is fixed.
"""
import base64
import hashlib
import json
import os
import sys
import time

# Launch flags to repeat; value = number of arguments the flag takes.
KEEP_FLAGS = {"--permission-mode": 1, "--model": 1, "--dangerously-skip-permissions": 0}


def frame(pid, now, argv, token):
    words = ",".join(base64.b64encode(a.encode()).decode() for a in argv)
    body = f"pid={pid}:time={now}:argv={words}"
    mac = hashlib.sha256(f"{body}:{token}".encode()).hexdigest()
    return f"\x1b]7577;{body}:mac={mac}\x1b\\".encode()


def kept_flags(args):
    out = []
    for i, arg in enumerate(args):
        if arg.split("=", 1)[0] in KEEP_FLAGS:
            out += [arg] if "=" in arg else args[i : i + 1 + KEEP_FLAGS[arg]]
    return out


def claude_pid():
    # The long-lived claude process, not this hook: herdr drops a command about
    # two seconds after the process that reported it is gone.
    pid = os.getppid()
    while pid > 1:
        with open(f"/proc/{pid}/stat") as f:
            stat = f.read()
        name, rest = stat[stat.index("(") + 1 :].rsplit(")", 1)
        if "claude" in name:
            return pid
        pid = int(rest.split()[1])
    return None


def has_prompt(path):
    try:
        with open(path, "rb") as f:
            return any(b'"type":"user"' in line for line in f)
    except OSError:
        return False


def moved_on(pid, session):
    try:
        with open(os.path.expanduser(f"~/.claude/sessions/{pid}.json")) as f:
            return json.load(f).get("sessionId", session) != session
    except (OSError, ValueError):
        return False


def main():
    token = os.environ.get("OSC7577_TOKEN")
    event = json.load(sys.stdin)
    if not token or event.get("agent_id"):
        return
    pid = claude_pid()
    if not pid:
        return
    with open(f"/proc/{pid}/cmdline") as f:
        args = f.read().split("\0")[1:-1]
    if "-p" in args or "--print" in args:
        return
    session = event["session_id"]
    prompted = event.get("hook_event_name") == "UserPromptSubmit"

    if os.fork():
        return  # never make Claude wait
    os.setsid()
    null = os.open(os.devnull, os.O_RDWR)
    for fd in (0, 1, 2):
        os.dup2(null, fd)
    # herdr can miss a report while many sessions start at once, so repeat it.
    for delay in (0,) if prompted else (0, 15, 30, 45):
        time.sleep(delay)
        if delay and moved_on(pid, session):
            return
        # A session without a prompt has nothing to resume: start a fresh one.
        resume = prompted or has_prompt(event.get("transcript_path") or "")
        argv = ["claude", *kept_flags(args), *(["--resume", session] if resume else [])]
        # Hooks have no terminal of their own; write to Claude's, in one piece.
        tty = os.open(f"/proc/{pid}/fd/1", os.O_WRONLY | os.O_NOCTTY)
        if os.isatty(tty):
            os.write(tty, frame(pid, int(time.time()), argv, token))
        os.close(tty)


def selftest():
    # Vector published with the protocol, also used by herdr-core's own tests.
    want = "9dbb99bfb856749a87563839d7ce9062818d78cf25909db93f309e0cd3b1909b"
    got = frame(74877, 1795543200, ["nvim", "-S", "/home/user/.local/state/nvim/sessions/8f2c1d.vim"], "dummy-token-replace-me")
    assert want.encode() in got, got
    assert kept_flags(["--permission-mode", "auto", "--worktree", "--continue"]) == ["--permission-mode", "auto"]
    assert kept_flags(["--model=opus", "-r", "x", "fix it"]) == ["--model=opus"]
    print("ok")


if sys.argv[1:] == ["--selftest"]:
    selftest()
else:
    try:
        main()
    except Exception:
        pass  # a broken report must never disturb Claude
