#!/usr/bin/env python3
"""Self-check for home/standup/standup.py. Run: python3 tests/standup-test.py"""
import datetime as dt
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent.parent / "home/standup"))
sys.dont_write_bytecode = True
import standup as s  # noqa: E402

ME = "me@example.com"
assert s.allowed_send({"to": [ME], "subject": "x", "htmlBody": "y"}, ME)
for bad in ({}, {"to": []}, {"to": ME}, {"to": ["other@example.com"]}, {"to": [ME, "other@example.com"]},
            {"to": [ME], "cc": ["o@example.com"]}, {"to": [ME], "bcc": ["o@example.com"]},
            {"to": [ME], "draftId": "d1"}, {"to": [ME], "attachments": [{"content": "eA=="}]}):
    assert not s.allowed_send(bad, ME), bad

for now, want in (((2026, 12, 30, 10), "2026-12-29"),   # Wednesday
                  ((2026, 12, 28, 10), "2026-12-25"),   # Monday reaches back to Friday
                  ((2026, 12, 27, 10), "2026-12-25")):  # Sunday
    got = s.window_start(dt.datetime(*now).astimezone())
    assert (got.date().isoformat(), got.hour) == (want, 0), (now, got)


def rec(kind, when, text="", **more):
    return json.dumps({"type": kind, "timestamp": when, "message": {"content": text}, **more}, separators=(",", ":"))


human = {"origin": {"kind": "human"}, "cwd": "/home/x/w/app"}
lines = ['{"type":"ai-title","aiTitle":"T"}',
         rec("user", "2026-12-28T00:00:00Z", "too old", **human),
         rec("user", "2026-12-29T09:00:00Z", "ship it", **human),
         rec("user", "2026-12-29T09:00:01Z", "injected by a hook"),
         rec("assistant", "2026-12-29T09:01:00Z", [{"type": "text", "text": "shipped"}]),
         "not json \"type\":\"user\""]
out = s.read_session(lines, "2026-12-29T00:00:00Z", ["/w/app"])
assert "## T" in out and "me: ship it" in out and "claude: shipped" in out
assert "too old" not in out and "injected" not in out
assert s.read_session(lines, "2026-12-29T00:00:00Z", ["/w/other"]) is None
assert s.read_session(lines, "2026-12-30T00:00:00Z", ["/w/app"]) is None

use = json.dumps({"message": {"content": [{"type": "tool_use", "id": "a", "name": s.SEND}]}})
res = {"type": "tool_result", "tool_use_id": "a"}
assert s.sent(use + "\n" + json.dumps({"message": {"content": [res]}}))
assert not s.sent(use + "\n" + json.dumps({"message": {"content": [{**res, "is_error": True}]}}))
assert not s.sent(use)
print("PASS")
