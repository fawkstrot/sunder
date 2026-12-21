"""Exercise CLI selection and failure propagation using real child processes."""
import ast
import contextlib
import importlib.util
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch


spec = importlib.util.spec_from_file_location("sunder_tools", Path(__file__).parents[1] / "tools/sunder.py")
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)


class TestCatalog(unittest.TestCase):
    def test_every_test_script_is_a_root_or_reachable_nested_scenario(self):
        tests = tool.ROOT / "tests"
        regression = tests / "regression"
        roots = tool.select_tests(None)
        self.assertEqual(len(roots), len(set(roots)), "Duplicate CLI test roots")
        pending = [regression / case if case in tool.REGRESSIONS else tests / case for case in roots]
        scripts = set(tests.rglob("test_*.py"))
        reached = set()
        while pending:
            path = pending.pop()
            if path in reached:
                continue
            self.assertIn(path, scripts, f"Missing or invalid test entry {path}")
            reached.add(path)
            if not path.is_relative_to(regression):
                continue
            # Historical chains use top-level exec(open("work/test_…").read()).
            # A comment, unused string or disabled branch must not register a test.
            for statement in ast.parse(path.read_text(encoding="utf-8-sig")).body:
                if not isinstance(statement, ast.Expr) or not isinstance(statement.value, ast.Call):
                    continue
                call = statement.value
                if not isinstance(call.func, ast.Name) or call.func.id != "exec":
                    continue
                for node in ast.walk(call.args[0]):
                    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "open":
                        name = ast.literal_eval(node.args[0])
                        if Path(name).match("test_*.py"):
                            pending.append(regression / name)
        self.assertEqual(scripts, reached, "Register unreferenced tests in tools/sunder.py or a scenario chain")


class RunnerTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.work = self.root / "tests/regression/work"
        self.work.mkdir(parents=True)
        self.addons = self.root / "Interface/AddOns"
        (self.addons / "Sunder").mkdir(parents=True)
        (self.addons / "Sunder/original").touch()
        (self.work / "test_one.py").write_text(
            "assert os.environ['SUNDER_ADDON_ROOT'] and __name__ == '__main__'\n"
            "with open('work/ran', 'a') as log: log.write('1')\n"
        )
        (self.work / "test_chain.py").write_text("exec(open('work/nested.py').read())")
        (self.work / "nested.py").write_text("raise AssertionError('nested failure marker')")
        (self.root / "tests/test_other.py").write_text("raise RuntimeError('tool failure marker')")
        fixture = patch.multiple(tool, ROOT=self.root,
                                 REGRESSIONS=("work/test_one.py", "work/test_chain.py"),
                                 TOOLING=("test_other.py",))
        fixture.start()
        self.addCleanup(fixture.stop)
        self.output = io.StringIO()

    def cli(self, *args):
        with patch.object(sys, "argv", ["sunder.py", *args]), contextlib.redirect_stdout(self.output), \
                contextlib.redirect_stderr(self.output):
            tool.main()
        return self.output.getvalue()

    def test_focus_deduplicates_aliases_and_reports_time(self):
        output = self.cli("test", "--jobs", "1", "--focus", "one", "test_one", "--focus", "work/test_one.py")
        self.assertEqual((self.work / "ran").read_text(), "1")
        self.assertRegex(output, r"PASS work/test_one.py .*\d+\.\d+s")
        self.assertNotIn("failure marker", output)

    def test_list_does_not_execute(self):
        output = self.cli("test", "--list")
        for name in ("work/test_one.py", "work/test_chain.py", "test_other.py"):
            self.assertIn(name, output)
        self.assertFalse((self.work / "ran").exists())

    def test_optional_check_results_survive_successful_root(self):
        (self.work / "test_one.py").write_text(
            "print('PASS optional native input check')\n"
            "print('SKIP optional icon check: source unavailable')\n"
            "print('unrelated chatter')\n"
        )
        output = self.cli("test", "--focus", "one")
        self.assertIn("PASS optional native input check", output)
        self.assertIn("SKIP optional icon check: source unavailable", output)
        self.assertNotIn("unrelated chatter", output)

    def test_rejects_partial_matches_and_invalid_worker_counts_before_launch(self):
        for args in (("--focus", "one", "chai"), ("--focus", "nested"), ("--focus", "../one"),
                     ("--focus",), ("--jobs", "0"), ("--jobs", "9")):
            with self.subTest(args=args), self.assertRaises(SystemExit) as result:
                self.cli("test", *args)
            self.assertEqual(result.exception.code, 2)
        self.assertFalse((self.work / "ran").exists())

    def test_install_runs_every_root_and_fails_before_mutation(self):
        with self.assertRaises(RuntimeError):
            self.cli("deploy", "--addons", str(self.addons))
        output = self.output.getvalue()
        self.assertIn("nested failure marker", output)
        self.assertIn("tool failure marker", output)
        self.assertLess(output.index("FAIL test_other.py"), output.index("FAIL work/test_chain.py"))
        self.assertEqual((self.work / "ran").read_text(), "1")
        self.assertTrue((self.addons / "Sunder/original").is_file())
        self.assertFalse((self.root / ".local").exists())

    def test_installed_hash_mismatch_restores_both_original_folders(self):
        old_loader = self.addons / "ROTBOTForever"
        old_loader.mkdir()
        (old_loader / "old.toc").write_text("existing loader")
        source = {"Sunder": {Path("Sunder.toc"): b"## Version: fixture\n",
                             Path("Sunder/foo.lua"): b"return true"},
                  "ROTBOTForever": {Path("ROTBOTForever.toc"): b"## Version: fixture\n"}}
        with patch.object(tool, "tests", return_value=source), patch.object(tool, "snapshot", return_value=source), \
                patch.object(tool, "digest", return_value="corrupt"):
            with self.assertRaisesRegex(RuntimeError, "hash verification"):
                self.cli("deploy", "--addons", str(self.addons))
        self.assertEqual(list((self.addons / "Sunder").iterdir()), [self.addons / "Sunder/original"])
        self.assertEqual((old_loader / "old.toc").read_text(), "existing loader")
        self.assertFalse((old_loader / "ROTBOTForever.toc").exists())
        self.assertFalse((self.root / ".local/last-deploy.json").exists())

    def test_nested_failure_alone_fails_the_full_run(self):
        (self.root / "tests/test_other.py").write_text("print('passed')")
        with self.assertRaisesRegex(RuntimeError, "work/test_chain.py"):
            self.cli("test")
        self.assertIn("nested failure marker", self.output.getvalue())

    def test_dry_run_checks_source_and_targets_without_running_roots(self):
        self.cli("deploy", "--dry-run", "--addons", str(self.addons))
        with patch.object(tool, "ADDON", self.root / "missing"):
            with self.assertRaises(FileNotFoundError):
                self.cli("deploy", "--dry-run", "--addons", str(self.addons))
        (self.addons / "ROTBOTForever").touch()
        with self.assertRaises(ValueError):
            self.cli("deploy", "--dry-run", "--addons", str(self.addons))
        self.assertFalse((self.work / "ran").exists())
        self.assertFalse((self.root / ".local").exists())


if __name__ == "__main__":
    unittest.main()
