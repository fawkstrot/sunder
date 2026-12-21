"""Launcher isolation and diagnostic classification; no installed simulator needed."""
import contextlib
import io
import json
import importlib.util
from pathlib import Path
import unittest
import tempfile
from unittest.mock import Mock, patch

spec = importlib.util.spec_from_file_location('simulator', Path(__file__).parents[1]/'tools/simulator.py')
sim = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sim)

class SimulatorWorkflow(unittest.TestCase):
    def test_upstream_runner_stages_only_disposable_copy(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)/'repo'
            (root/'addon/Sunder').mkdir(parents=True)
            (root/'addon/Sunder/Sunder.toc').write_text('source')
            (root/'tests/simulator/suite').mkdir(parents=True)
            (root/'tests/simulator/suite/check.lua').write_text('test')
            with patch.object(sim,'ROOT',root):
                addons=sim.stage_tests(Path(tmp)/'run')
                cmd=sim.command('tests',Path(tmp)/'WTF','startup',addons)
            self.assertEqual(cmd[-2:],['run-tests','Sunder'])
            self.assertNotIn('--exec-lua',cmd)
            self.assertNotIn('--window-size',cmd)
            self.assertTrue((addons/'Sunder/tests/check.lua').is_file())
            self.assertFalse((root/'addon/Sunder/tests').exists())
    def test_named_result_requires_real_summary(self):
        self.assertIsNone(sim.test_summary('startup okay'))
        self.assertEqual(sim.test_summary('4 tests, \x1b[32m3 passed\x1b[0m, 1 failed'),{'total':4,'passed':3,'failed':1})
    def test_runtime_error_outweighs_passing_named_summary(self):
        # The upstream tool reports success even after a delayed script fails.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root/'Data/data').mkdir(parents=True)
            binary = root/'wow-sim'
            binary.touch()
            def launch(*args, stdout, stderr, **kwargs):
                stderr.write(diagnostics + '\n7 tests, 7 passed, 0 failed\n')
                return Mock(wait=lambda **kwargs: 0)
            with (patch.object(sim,'LOCAL',root), patch.object(sim,'binary',return_value=binary),
                  patch.object(sim,'stage_tests',return_value=root/'AddOns'),
                  patch.object(sim.subprocess,'Popen',side_effect=launch),
                  patch.object(sim.sys,'argv',['simulator.py','tests','--install',str(root)]),
                  contextlib.redirect_stdout(io.StringIO())):
                diagnostics = 'Lua error: Interface/AddOns/Blizzard_SocialToast/SocialToast.lua:54: missing function'
                self.assertEqual(sim.main(),0)
                diagnostics += '\nLua error: [OnTextChanged] frame=#70 addon=__BuiltIn source=@Interface/AddOns/Sunder/Sunder/Modules/MessageSearchView.lua:377: nil context'
                self.assertEqual(sim.main(),1)
                report = json.loads((root/'latest-tests.json').read_text())
                self.assertEqual(report['test_summary']['passed'],7)
                self.assertIn('nil context',report['addon_errors'][0])
                diagnostics = "Lua error: assertion failed!\nstack traceback:\n\t.../AddOns/Sunder/Sunder/Modules/ChatCopy.lua:42: in function 'ShowLog'"
                self.assertEqual(sim.main(),1)
    def test_failed_screenshot_scenario_without_a_path(self):
        message = 'Lua error: [exec-lua] error: Lua error: The estimated flip did not lead the results'
        self.assertEqual(sim.addon_errors(message),[message])
        self.assertEqual(sim.addon_errors('[exec-lua] error: nil value'),['[exec-lua] error: nil value'])
        self.assertEqual(sim.addon_errors('SUNDER_SIM_PASS: ok'),[])
    def test_error_parser_requires_the_actual_report(self):
        self.assertIsNone(sim.parse_errors('[startup] queues []\nnot a report'))
        expected=[{'message':'Sunder fault','count':1}]
        self.assertEqual(sim.parse_errors('[startup] queues []\n'+json.dumps(expected)),expected)
    def test_isolated_commands(self):
        session = sim.LOCAL/'test/WTF'
        for mode in ('baseline','smoke','screenshot','gui'):
            cmd=sim.command(mode,session,'startup')
            self.assertIn('--no-saved-vars',cmd)
            self.assertEqual(cmd[cmd.index('--session-wtf-path')+1],str(session))
            self.assertEqual(cmd[cmd.index('--addons-path')+1],str(sim.ROOT/'addon'))
            self.assertEqual('--window-size' in cmd, mode=='gui')
            self.assertEqual('--no-addons' in cmd, mode=='baseline')
    def test_environment_removes_ambient_sources(self):
        with patch.dict(sim.os.environ,{'WOW_SIM_ADDONS_PATH':'private','WOW_SIM_STORAGE_DIR':'real','WOW_DATA_PATH':'wrong','WOW_PRODUCT':'wow'},clear=True):
            env=sim.environment(Path('test-install'))
        self.assertNotIn('WOW_SIM_ADDONS_PATH',env)
        self.assertNotIn('WOW_SIM_STORAGE_DIR',env)
        self.assertNotIn('WOW_DATA_PATH',env)
        self.assertEqual(env['WOW_SIM_NO_SAVED_VARS'],'1')
    def test_error_parser_does_not_treat_logs_as_empty_success(self):
        self.assertIsNone(sim.parse_errors('[startup] okay'))
        self.assertEqual(sim.parse_errors('marker\n[]'),[])
        self.assertEqual(sim.parse_errors('marker\n[{"message":"bad","count":1}]'),[{'message':'bad','count':1}])
    def test_baseline_never_hides_new_or_increased_errors(self):
        known=[{'message':'native missing API','count':2}]
        self.assertEqual(sim.added_errors(known,known),[])
        self.assertEqual(len(sim.added_errors([{'message':'native missing API','count':3},{'message':'Sunder failure','count':1}],known)),2)

if __name__=='__main__':unittest.main()
