"""Check Sunder's project entry points and replay decisions on synthetic run logs."""
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / ".agents/skills/sunder-hillclimb"
CHECKER = SKILL / "scripts/check_log.py"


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
        reference = SKILL / "references/iteration.md"
        for parent, source in ((ROOT, guide.decode("utf-8")), (SKILL, body),
                               (reference.parent, reference.read_text(encoding="utf-8"))):
            for link in re.findall(r"\]\(([^)#]+)", source):
                if "://" not in link:
                    self.assertTrue((parent / link).is_file(), link)

    def test_project_hook_is_an_unconditional_static_reminder(self):
        path = ROOT / ".codex/hooks.json"
        self.assertTrue(path.is_file(), "No project prompt hook")
        # Hook trust covers an exact definition. Pin the reviewed command and
        # its complete envelope before executing even a synthetic prompt.
        reminder = ("Apply .agents/skills/sunder-hillclimb/SKILL.md from the Sunder repository root "
                    "to this request. Respect the current scope. Ask one interactive question at a time when needed.")
        command = f'echo "{reminder}"'
        handler = {"type": "command", "command": command, "timeout": 5}
        config = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(config, {"hooks": {"UserPromptSubmit": [{"hooks": [handler]}]}})
        self.assertRegex(command, r'\Aecho "[a-zA-Z0-9 ./,-]+"\Z')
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
            self.assertEqual(outputs[0].strip('"'), reminder)  # cmd.exe retains the quotes
            self.assertIn((SKILL / "SKILL.md").relative_to(ROOT).as_posix(), outputs[0])
            self.assertEqual(list(nested.iterdir()), [])


class LogAudit(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.replay = staticmethod(runpy.run_path(str(CHECKER))["audit"])

    @staticmethod
    def sample(*tables):
        text = ""
        for i, rows in enumerate(tables):
            text += (f"## 2026-12-21 Example {i}\n\nA fixed test with independent evidence.\n\n"
                     "| Iter | Score / target | Checks | Review | Decision | Evidence |\n"
                     "| --- | --- | --- | --- | --- | --- |\n" + "".join(f"| {row} |\n" for row in rows))
        return text

    def audit(self, *tables, ok=True):
        if ok:
            return "\n".join(self.replay(self.sample(*tables)))
        with self.assertRaisesRegex(ValueError, r"line \d+"):
            self.replay(self.sample(*tables))

    baseline = "0 | 1 / 3 | PASS | - | BASELINE | First case passed."

    def test_active_log_and_checker_location(self):
        self.assertTrue(CHECKER.is_file(), "Missing read-only run checker")
        result = subprocess.run([sys.executable, str(CHECKER)], cwd=ROOT / "addon",
                                capture_output=True, encoding="utf-8", timeout=8)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(result.stdout.strip())

    def test_cli_preserves_unicode_log_and_reports_the_corrupt_line(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "HILLCLIMB_LOG.md"
            sample = self.sample([self.baseline]).replace("Example", "星标")
            for text, code in [(sample, 0), (sample + "| 1 | broken |\n", 1)]:
                path.write_bytes(text.encode("utf-8"))
                result = subprocess.run([sys.executable, str(CHECKER), str(path)], cwd=folder,
                                        env={**os.environ, "PYTHONIOENCODING": "cp1252"},
                                        capture_output=True, encoding="utf-8", timeout=8)
                self.assertEqual(result.returncode, code, result.stderr or result.stdout)
                self.assertEqual(path.read_bytes(), text.encode("utf-8"))
                if code:
                    self.assertIn("line 8", result.stderr)
                else:
                    self.assertIn("星标", result.stdout)

    def test_baseline_at_target_needs_review_and_evidence_tables_are_separate(self):
        reached = "0 | 3 / 3 | PASS | - | BASELINE | All cases already pass."
        self.assertIn("PENDING", self.audit([reached]))
        reviewed = self.sample([reached.replace("| - |", "| PASS |")])
        evidence = ("\n### Benchmark\n\n| Trial | Min | Mean | Median | Max |\n"
                    "| --- | --- | --- | --- | --- |\n| 1 | 4 | 6 | 7 | 8 |\n")
        self.assertIn("TARGET", self.replay(reviewed + evidence)[0])
        self.audit([reached.replace("| - |", "| REJECT |")], ok=False)
        self.audit([], ok=False)

    def test_evidence_paths_and_ratios_are_not_iteration_scores(self):
        base = self.sample([self.baseline])
        evidence = ("| Trial | File or ratio | Duration |\n| --- | --- | --- |\n"
                    "| 1 | addon/Sunder | 13 ms |\n| 2 | 3 / 5 | 11 ms |\n\n"
                    "| Run | API | Result | Min | Max |\n| --- | --- | --- | --- | --- |\n"
                    "| 1 | GetTime | PASS | 20 | 24 |\n")
        for notes in (evidence, "```text\n" + evidence + "```\n", "<!--\n" + evidence + "-->\n"):
            with self.subTest(notes=notes):
                self.assertEqual(self.replay(base + "\n### Benchmark\n\n" + notes), self.replay(base))

    def test_hidden_or_damaged_decisions_are_never_accepted(self):
        done = self.sample([self.baseline, "1 | 3 / 3 | PASS | PASS | KEPT | Approved."])
        for invalid in ("\n".join("    " + line for line in done.splitlines()),
                        "<!--\n" + done + "-->\n", done.replace("| Iter", "<!--\n| Iter") + "-->\n",
                        done.replace("| Evidence |", "| Evidence X"),
                        self.sample([self.baseline]) + "\n| 1 | 3 | PASS | PASS | KEPT | No target. |\n"):
            with self.subTest(sample=invalid):
                with self.assertRaisesRegex(ValueError, r"line \d+"):
                    self.replay(invalid)

    def test_only_a_real_closing_fence_exposes_records(self):
        done = self.sample([self.baseline, "1 | 3 / 3 | PASS | PASS | KEPT | Approved."])
        for mark in ("`", "~"):
            opener = mark * 4
            for false_close in (opener + "text", "    " + opener, opener[:3], "\t" + opener):
                wrapped = f"{opener}markdown\n{false_close}\n{done}{false_close}\n{opener}\n"
                with self.subTest(example=wrapped), self.assertRaisesRegex(ValueError, r"line \d+"):
                    self.replay(wrapped)
            for close in (opener, "   " + opener + mark + " \t"):
                self.assertIn("TARGET", self.replay(f"{opener}text\nNotes\n{close}\n\n{done}")[0])
        for tag in ("pre", "script", "style", "textarea"):
            with self.subTest(tag=tag), self.assertRaisesRegex(ValueError, r"line \d+"):
                self.replay(f"<{tag}>\n{done}</{tag}>\n")

    def test_adjacent_html_blocks_cannot_expose_an_example(self):
        done = self.sample([self.baseline, "1 | 3 / 3 | PASS | PASS | KEPT | Approved."])
        for start, end in (("<!--", "-->"), ("<pre>", "</pre>"), ("<TEXTAREA>", "</textarea>")):
            for content in ("first", "\nfirst\n"):
                example = f"{start}{content}{end} {start}\n{done}{end}\n"
                with self.subTest(example=example), self.assertRaisesRegex(ValueError, r"line \d+"):
                    self.replay(example)
            self.assertIn("TARGET", self.replay(f"{start}\nNotes\n{end}\n\n{done}")[0])

    def test_benchmark_with_similar_header_cannot_swallow_appended_decisions(self):
        base = self.sample([self.baseline])
        benchmark = ("| Iter | Score / target | ms |\n| --- | --- | --- |\n"
                     "| 1 | 2 / 3 | 12 |\n")
        self.assertEqual(self.replay(base + "\n" + benchmark), self.replay(base))
        self.assertEqual(self.replay(base + "\n```\n" + benchmark + "```\n"), self.replay(base))
        misplaced = "| 1 | 3 / 3 | FAIL | - | REVERTED | Slower. |\n"
        other = "| Run | File | Time |\n| --- | --- | --- |\n| 1 | addon/Sunder | 13 |\n"
        with self.assertRaisesRegex(ValueError, r"line \d+"):
            self.replay(base + "\n" + other + misplaced)

    def test_only_complete_decision_records_are_reserved_in_a_benchmark(self):
        base = self.sample([self.baseline])
        header = ("\n### Benchmark\n\n| Trial | File | Duration | Actual | Expected | Result |\n"
                  "| --- | --- | --- | --- | --- | --- |\n")
        for measurement in ("1 | addon/Sunder | 13 ms | PENDING | PENDING | PASS",
                            "1 | addon/Sunder | PASS | PASS | BASELINE | Sample",
                            "1 | 2 / 3 | 13 ms | PASS | KEPT | Sample",
                            "1 | 2 / 3 | PASS | 13 ms | KEPT | Sample",
                            "1 | 2 / 3 | PASS | PASS | FAST | Sample",
                            "Run | 2 / 3 | PASS | PASS | REVERTED | Sample"):
            with self.subTest(measurement=measurement):
                self.assertEqual(self.replay(base + header + f"| {measurement} |\n"), self.replay(base))
        for misplaced in (self.baseline, "1 | 2 / 3 | PASS | PASS | KEPT | Sample",
                          "7 | - / 0.25 | FAIL | - | REVERTED | Failed.",
                          "2 | 0.26 / 0.25 | PASS | - | PENDING | Trial."):
            with self.subTest(misplaced=misplaced), self.assertRaisesRegex(ValueError, r"line \d+"):
                self.replay(base + header + f"| {misplaced} |\n")

    def test_orphaned_examples_and_repeated_run_titles_cannot_invent_gains(self):
        start = self.sample([self.baseline])
        next_row = "| 1 | 3 / 3 | PASS | PASS | KEPT | Example. |\n"
        for invalid in (start + "\n```text\n" + next_row + "```\n",
                        "```markdown\n" + start + next_row + "```\n",
                        start + "\n| 1 | 3 / 3 | FAIL |\n",
                        start + "\n| 1 | 3 / 3 | PASS | KEPT |\n",
                        start.replace("## ", "# ") + start,
                        start + start.replace("Example", "EXAMPLE") + next_row,
                        start + next_row.replace("Example.", "| Extra."),
                        start + next_row.lstrip("| "),
                        start + next_row + "<<<<<<< HEAD\n=======\n>>>>>>> experiment\n"):
            with self.subTest(sample=invalid):
                with self.assertRaisesRegex(ValueError, r"line \d+"):
                    self.replay(invalid)

    def test_gate_rejections_do_not_raise_the_bar_or_approve_a_pending_candidate(self):
        rows = [self.baseline, "1 | 3 / 3 | FAIL | - | REVERTED | Regression.",
                "2 | 3 / 3 | PASS | REJECT | REVERTED | Missing result.",
                "3 | 2 / 3 | PASS | PASS | KEPT | No losses."]
        self.assertIn("best 2 / 3, streak 0, CONTINUE", self.audit(rows))
        pending = "4 | 3 / 3 | PASS | - | PENDING | Awaiting review."
        self.assertIn("best 2 / 3, streak 0, PENDING", self.audit(rows + [pending]))
        self.audit(rows + [pending, "5 | 3 / 3 | PASS | PASS | KEPT | Skipped review."], ok=False)
        self.assertIn("TARGET", self.audit(rows + ["4 | 3 / 3 | PASS | PASS | KEPT | Approved."]))

    def test_replan_then_stop_and_restart_for_a_different_goal(self):
        rows = [self.baseline] + [f"{n} | 1 / 3 | PASS | - | REVERTED | Flat." for n in range(1, 11)]
        self.assertIn("streak 3, REPLAN", self.audit(rows[:4]))
        self.assertIn("streak 9, REPLAN", self.audit(rows[:10]))
        other = ["0 | 0 / 0.25 | FAIL | - | BASELINE | Reproducible.",
                 "1 | - / 0.25 | FAIL | - | REVERTED | No measurement.",
                 "2 | 0.26 / 0.25 | PASS | PASS | KEPT | Approved gain."]
        summary = self.audit(rows, other)
        self.assertIn("best 1 / 3, streak 10, STOP", summary)
        self.assertIn("best 0.26 / 0.25, streak 0, TARGET", summary)
        self.audit(rows + ["11 | 3 / 3 | PASS | PASS | KEPT | Late."], ok=False)
        self.audit(other + ["3 | 1 / 0.25 | PASS | PASS | KEPT | Already met."], ok=False)

    def test_invalid_keeps_and_corrupt_history_are_rejected(self):
        for bad in ("1 | 1 / 3 | PASS | PASS | KEPT | Flat.",
                    "1 | 0 / 3 | PASS | PASS | KEPT | Worse.",
                    "1 | 2 / 3 | PASS | REJECT | KEPT | Rejected.",
                    "1 | 2 / 3 | FAIL | PASS | KEPT | Broken.",
                    "1 | 2 / 3 | PASS | - | KEPT | Unreviewed.",
                    "1 | 2 / 3 | PASS | PASS | REVERTED | Contradiction.",
                    "1 | 2 / 2 | PASS | PASS | KEPT | Lower target.",
                    "1 | NaN / 3 | PASS | PASS | KEPT | No score.",
                    "1 | 2 / 3 | PASS | PASS | KEPT | ",
                    "2 | 2 / 3 | PASS | PASS | KEPT | Gap.",
                    "1 | broken", self.baseline):
            with self.subTest(row=bad):
                self.audit([self.baseline, bad], ok=False)


if __name__ == "__main__":
    unittest.main()
