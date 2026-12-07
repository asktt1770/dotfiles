#!/usr/bin/env python3
"""Exercise redmine.nu against a fake Redmine server and a fake Keychain."""

from __future__ import annotations

import http.server
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import unittest


SCRIPT = Path(__file__).with_name("redmine.nu")
KEY = "fixture-key"

FAKE_SECURITY = r"""#!/bin/sh
# Only the fixture server has a key.
case "$*" in
  *"-s redmine:127.0.0.1:$FIXTURE_PORT -w"*) echo fixture-key ;;
  *) echo "item not found" >&2; exit 44 ;;
esac
"""


class FakeRedmine(http.server.BaseHTTPRequestHandler):
    issues: dict[int, dict]
    requests: list[tuple[str, str, dict | None]]
    workflow_blocks: set[str]

    def log_message(self, *_args):
        pass

    def reply(self, status: int, body: object, content_type="application/json"):
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def authorised(self) -> bool:
        if self.headers.get("X-Redmine-API-Key") != KEY:
            self.reply(401, b"")
            return False
        return True

    def do_GET(self):
        self.requests.append(("GET", self.path, None))
        if not self.authorised():
            return
        path = self.path.split("?")[0]
        if path.startswith("/issues/"):
            issue_id = int(path.removeprefix("/issues/").removesuffix(".json"))
            if issue_id not in self.issues:
                return self.reply(404, b"")
            return self.reply(200, {"issue": self.issues[issue_id]})
        if path == "/users/current.json":
            return self.reply(200, {"user": {"id": 7}})
        if path == "/trackers.json":
            return self.reply(200, {"trackers": [{"id": 1, "name": "Bug"}, {"id": 2, "name": "Task"}]})
        if path.startswith("/attachments/download/"):
            return self.reply(200, b"PNG", "image/png")
        if path == "/redirect/issues/1.json":
            self.send_response(302)
            self.send_header("Location", "http://example.invalid/")
            self.end_headers()
            return
        self.reply(404, b"")

    def body(self) -> dict:
        return json.loads(self.rfile.read(int(self.headers["Content-Length"])))

    def do_POST(self):
        body = self.body()
        self.requests.append(("POST", self.path, body))
        if not self.authorised():
            return
        if self.path == "/issues.json":
            fields = body["issue"]
            if not fields.get("subject"):
                return self.reply(422, {"errors": ["Subject cannot be blank"]})
            new_id = max(self.issues) + 1
            self.issues[new_id] = {"id": new_id, **fields}
            created = {"id": new_id}
            if fields["subject"] != "Orphan":
                created["parent"] = {"id": fields["parent_issue_id"]}
            return self.reply(201, {"issue": created})
        self.reply(404, b"")

    def do_PUT(self):
        body = self.body()
        self.requests.append(("PUT", self.path, body))
        if not self.authorised():
            return
        issue_id = int(self.path.removeprefix("/issues/").removesuffix(".json"))
        status_id = body["issue"].get("status_id")
        if status_id is not None:
            status = next(s for s in self.issues[issue_id]["allowed_statuses"] if s["id"] == status_id)
            if status["name"] not in self.workflow_blocks:
                self.issues[issue_id]["status"] = status
        self.send_response(204)
        self.end_headers()


def issue_fixture() -> dict:
    return {
        "id": 1,
        "project": {"id": 3, "name": "Project"},
        "tracker": {"id": 2, "name": "Task"},
        "status": {"id": 1, "name": "New"},
        "priority": {"id": 2, "name": "Normal"},
        "author": {"id": 7, "name": "Me"},
        "subject": "Parent",
        "description": "Do it",
        "children": [],
        "relations": [],
        "attachments": [
            {
                "filename": "screen shot.png",
                "content_type": "image/png",
                "filesize": 3,
                "description": "",
                "content_url": "",
            }
        ],
        "allowed_statuses": [{"id": 1, "name": "New"}, {"id": 2, "name": "In Progress"}, {"id": 3, "name": "Closed"}],
        "journals": [
            {"user": {"name": "Me"}, "created_on": "2026-12-01T00:00:00Z", "notes": "", "details": []},
            {"user": {"name": "Me"}, "created_on": "2026-12-02T00:00:00Z", "notes": "Note", "details": []},
        ],
    }


class RedmineScriptTest(unittest.TestCase):
    def setUp(self):
        handler = type("Handler", (FakeRedmine,), {"issues": {1: issue_fixture()}, "requests": [], "workflow_blocks": {"Closed"}})
        self.handler = handler
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.port = self.server.server_address[1]
        self.base = f"http://127.0.0.1:{self.port}"
        self.tmp = tempfile.TemporaryDirectory()
        bin_dir = Path(self.tmp.name, "bin")
        bin_dir.mkdir()
        security = bin_dir / "security"
        security.write_text(FAKE_SECURITY)
        security.chmod(0o755)
        self.env = {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}", "FIXTURE_PORT": str(self.port)}

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.tmp.cleanup()

    def run_script(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run([str(SCRIPT), *args], env=self.env, capture_output=True, text=True, timeout=120)

    def test_issue_shows_fields_and_drops_empty_journals(self):
        result = self.run_script("issue", f"{self.base}/issues/1#note-2")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("subject: Parent", result.stdout)
        self.assertIn("notes: Note", result.stdout)
        self.assertEqual(result.stdout.count("created_on"), 1)
        self.assertIn("include=journals", self.handler.requests[0][1])

    def test_unregistered_server_gets_no_request(self):
        result = self.run_script("issue", "http://127.0.0.1:1/issues/1")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No API key in the Keychain for redmine:127.0.0.1:1", result.stderr)
        self.assertEqual(self.handler.requests, [])

    def test_redirect_is_refused(self):
        self.env["FIXTURE_PORT"] = f"{self.port}/redirect"
        result = self.run_script("issue", f"{self.base}/redirect/issues/1")
        self.assertIn("Redirect encountered", result.stderr)

    def test_create_subtask_inherits_parent_and_notes_it(self):
        result = self.run_script("create", f"{self.base}/issues/1", "--subject", "Child", "--description", "Why")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), f"{self.base}/issues/2")
        posted = next(body for method, _, body in self.handler.requests if method == "POST")
        self.assertEqual(
            posted["issue"],
            {"project_id": 3, "tracker_id": 2, "parent_issue_id": 1, "assigned_to_id": 7, "subject": "Child", "description": "Why"},
        )
        self.assertNotIn("PUT", [method for method, _, _ in self.handler.requests])

    def test_create_reports_a_subtask_redmine_did_not_link(self):
        result = self.run_script("create", f"{self.base}/issues/1", "--subject", "Orphan")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f"Created {self.base}/issues/2, but Redmine did not link it", result.stderr)

    def test_create_with_tracker_and_server_error(self):
        result = self.run_script("create", f"{self.base}/issues/1", "--subject", "Child", "--tracker", "bug")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.handler.issues[2]["tracker_id"], 1)
        result = self.run_script("create", f"{self.base}/issues/1", "--subject", "Child", "--tracker", "Nope")
        self.assertIn("Unknown tracker: Nope", result.stderr)

    def test_comment(self):
        result = self.run_script("comment", f"{self.base}/issues/1", "Hello")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.handler.requests[-1], ("PUT", "/issues/1.json", {"issue": {"notes": "Hello"}}))

    def test_status_changes_and_detects_silent_refusal(self):
        result = self.run_script("status", f"{self.base}/issues/1", "in progress")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("now In Progress", result.stdout)
        result = self.run_script("status", f"{self.base}/issues/1", "Closed")
        self.assertIn("still 'In Progress'", result.stderr)
        result = self.run_script("status", f"{self.base}/issues/1", "Nope")
        self.assertIn("Available: New, In Progress, Closed", result.stderr)

    def test_attachment_download(self):
        result = self.run_script("attachment", f"{self.base}/attachments/download/5/screen%20shot.png", self.tmp.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(Path(self.tmp.name, "5-screen shot.png").read_bytes(), b"PNG")

    def test_attachment_name_cannot_leave_the_directory(self):
        out = Path(self.tmp.name, "out")
        result = self.run_script("attachment", f"{self.base}/attachments/download/6/..%2F..%2Fescape.png", str(out))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([f.name for f in out.iterdir()], ["6-escape.png"])


if __name__ == "__main__":
    unittest.main()
