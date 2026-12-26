"""Tests that a run which stops early says why on the issue.

Runs the real shell from factory.yml's authorize and report jobs, and scripts/intake.sh, with gh
and claude stubbed. Run: python3 -m unittest discover -s tests -v
"""

import os
import pathlib
import shutil
import subprocess
import tempfile
import textwrap
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASH = shutil.which("bash")
SHA = "a" * 40

GH_STUB = """#!/usr/bin/env bash
echo "$*" >> "$STUB_LOG"
case "$1 $2" in
  "api "*) [ -n "$STUB_ROLE" ] || exit 1; echo "$STUB_ROLE" ;;
  "issue comment")
    while [ $# -gt 0 ]; do
      if [ "$1" = --body-file ]; then cat "$2" >> "$STUB_LOG"; fi
      shift
    done ;;
esac
"""
CLAUDE_STUB = """#!/usr/bin/env bash
echo claude-called >> "$STUB_LOG"
echo '{"result":"{\\"verdict\\":\\"PROCEED\\",\\"risk\\":\\"low\\",\\"comment\\":\\"ok\\"}"}'
"""


def step_script(name):
    """Return the `run: |` block of the workflow step with this name."""
    lines = (ROOT / ".github/workflows/factory.yml").read_text(encoding="utf-8").splitlines()
    start = lines.index(f"      - name: {name}")
    run = lines.index("        run: |", start)
    block = []
    for line in lines[run + 1:]:
        if line and not line.startswith(" " * 10):
            break
        block.append(line)
    return textwrap.dedent("\n".join(block)) + "\n"


class StopMessageTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = pathlib.Path(tmp.name)
        for name, body in (("gh", GH_STUB), ("claude", CLAUDE_STUB)):
            stub = self.dir / name
            stub.write_text(body, encoding="utf-8", newline="\n")
            stub.chmod(0o755)

    def run_bash(self, script, **env):
        """Run a script like a GitHub step (bash -e). Return exit code, gh calls and step outputs."""
        path = self.dir / "step.sh"
        path.write_text(script, encoding="utf-8", newline="\n")
        log, out = self.dir / "log", self.dir / "out"
        log.write_text("")
        out.write_text("")
        base = {
            "PATH": f"{self.dir}{os.pathsep}{os.environ['PATH']}",
            "STUB_LOG": str(log),
            "STUB_ROLE": "",
            "GITHUB_OUTPUT": str(out),
            "GH_TOKEN": "x",
            "GH_REPO": "test/test",
            "ISSUE_NUMBER": "7",
        }
        done = subprocess.run([BASH, "-e", str(path)], env={**os.environ, **base, **env},
                              capture_output=True, text=True, check=False)
        return done.returncode, log.read_text(encoding="utf-8"), out.read_text(encoding="utf-8")

    def authorize(self, ref, role):
        script = step_script("Check factory_ref and the sender's role")
        return self.run_bash(script, FACTORY_REF=ref, SENDER="someone", STUB_ROLE=role)

    def report(self, **env):
        base = {"AUTHORIZE": "success", "REFUSED": "", "GATE_1": "", "GATE_2": ""}
        return self.run_bash(step_script("Comment and label the issue"), **{**base, **env})

    def intake(self, key):
        script = (ROOT / "scripts/intake.sh").read_text(encoding="utf-8")
        return self.run_bash(script, FACTORY_DIR=str(ROOT), ISSUE_TITLE="t", ISSUE_BODY="b",
                             ANTHROPIC_API_KEY=key)

    def test_authorize_accepts_admin_and_maintain(self):
        for role in ("admin", "maintain"):
            self.assertEqual(self.authorize(SHA, role)[::2], (0, ""))

    def test_authorize_refuses_a_tag_before_it_checks_the_role(self):
        for ref in ("v3.0.0", "main", SHA[:-1], SHA + "a"):
            self.assertEqual(self.authorize(ref, "admin"), (1, "", "refused=ref\n"))

    def test_authorize_refuses_other_roles(self):
        for role in ("write", "triage", "read", "custom-role"):
            self.assertEqual(self.authorize(SHA, role)[::2], (1, "refused=role\n"))

    def test_authorize_fails_closed_when_the_role_lookup_fails(self):
        code, _, out = self.authorize(SHA, "")
        self.assertNotEqual(code, 0)
        self.assertEqual(out, "")

    def test_report_explains_a_refused_run(self):
        for refused, text in (("ref", "40-character commit SHA"), ("role", "admin or maintain"),
                              ("", "run log has the reason")):
            code, log, _ = self.report(AUTHORIZE="failure", REFUSED=refused)
            self.assertEqual(code, 0)
            self.assertIn(text, log)
            self.assertIn("--remove-label factory", log)
            self.assertIn("--add-label needs-human", log)
            self.assertNotIn("Gate result", log)

    def test_report_still_gives_the_gate_results(self):
        code, log, _ = self.report(GATE_1="fail", GATE_2="fail")
        self.assertEqual(code, 0)
        self.assertIn("attempt 1 fail, attempt 2 fail", log)
        self.assertIn("--add-label needs-human", log)
        self.assertNotIn("Factory did not start", log)

    def test_intake_names_a_missing_api_key(self):
        code, log, out = self.intake("")
        self.assertEqual((code, out), (0, "proceed=false\n"))
        self.assertIn("API key is missing", log)
        self.assertIn("--add-label needs-human", log)
        self.assertNotIn("claude-called", log)

    def test_intake_calls_the_model_when_the_key_is_set(self):
        code, log, out = self.intake("placeholder")
        self.assertEqual((code, out), (0, "proceed=true\n"))
        self.assertIn("claude-called", log)
        self.assertNotIn("API key is missing", log)


if __name__ == "__main__":
    unittest.main()
