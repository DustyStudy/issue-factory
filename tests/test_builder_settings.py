"""Tests for builder-settings.json. Run: python3 -m unittest discover -s tests -v"""

import json
import pathlib
import unittest

SETTINGS = pathlib.Path(__file__).resolve().parent.parent / "builder-settings.json"


class DenyListTest(unittest.TestCase):
    def test_builder_cannot_edit_protected_paths(self):
        deny = set(json.loads(SETTINGS.read_text(encoding="utf-8"))["permissions"]["deny"])
        # factory/ is where the workflow checks the factory out before moving it to $RUNNER_TEMP.
        for path in (".git/**", ".github/**", ".claude/**", "scripts/factory/**", "factory/**"):
            for tool in ("Edit", "Write"):
                self.assertIn(f"{tool}({path})", deny)

    def test_builder_has_no_network_or_env_shell(self):
        deny = set(json.loads(SETTINGS.read_text(encoding="utf-8"))["permissions"]["deny"])
        for rule in ("Bash(git:*)", "Bash(gh:*)", "Bash(curl:*)", "Bash(wget:*)",
                     "Bash(env:*)", "Bash(printenv:*)", "WebFetch", "WebSearch", "Read(//proc/**)"):
            self.assertIn(rule, deny)


if __name__ == "__main__":
    unittest.main()
