"""Check Sunder's project entry points without running arbitrary hook code."""
import json
from pathlib import Path
import re
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / ".agents/skills/sunder-hillclimb"


class ProjectWorkflow(unittest.TestCase):
    def test_project_guide_fits_and_routes_to_a_discoverable_skill(self):
        guide = (ROOT / "AGENTS.md").read_bytes()
        self.assertLessEqual(len(guide), 32 * 1024, "Default Codex project instruction budget exceeded")
        entry = SKILL / "SKILL.md"
        self.assertIn(entry.relative_to(ROOT).as_posix(), guide.decode("utf-8").split("## Scope")[0])
        header, metadata, body = entry.read_text(encoding="utf-8").split("---", 2)
        self.assertFalse(header.strip())
        self.assertIn(f"name: {SKILL.name}", metadata.splitlines())
        self.assertRegex(metadata, r"(?m)^description: \S")
        for parent, source in ((ROOT, guide.decode("utf-8")), (SKILL, body)):
            for link in re.findall(r"\]\(([^)#]+)", source):
                if "://" not in link:
                    self.assertTrue((parent / link).is_file(), link)

    def test_project_hook_is_an_unconditional_static_reminder(self):
        path = ROOT / ".codex/hooks.json"
        self.assertTrue(path.is_file(), "No project prompt hook")
        hooks = json.loads(path.read_text(encoding="utf-8"))["hooks"]
        group, = hooks["UserPromptSubmit"]
        self.assertNotIn("matcher", group)
        hook, = group["hooks"]
        self.assertEqual(hook["type"], "command")
        self.assertFalse(hook.get("async"))
        command = hook["command"]
        # Only run a literal shell built-in. Never execute arbitrary repository
        # commands during validation, even for a proposed hook change.
        self.assertRegex(command, r'\Aecho "[a-zA-Z0-9 ./,-]+"\Z')
        self.assertNotIn("commandWindows", hook)
        with tempfile.TemporaryDirectory() as folder:
            nested = Path(folder) / "Sunder checkout" / "addon"
            nested.mkdir(parents=True)
            outputs = []
            for cwd, prompt in [(folder, "private alpha"), (nested, "private beta $(exit 9)")]:
                result = subprocess.run(command, cwd=cwd, shell=True, timeout=5, capture_output=True,
                                        text=True, check=True, input=json.dumps({"prompt": prompt}))
                self.assertFalse(result.stderr)
                self.assertNotIn("private", result.stdout)
                outputs.append(result.stdout.strip())
            self.assertEqual(outputs[0], outputs[1])
            self.assertIn((SKILL / "SKILL.md").relative_to(ROOT).as_posix(), outputs[0])
            self.assertEqual(list(nested.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
