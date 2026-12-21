"""Isolated, pinned WoW Forever UI simulator workflow. Never deploys to WoW."""
from __future__ import annotations
import argparse
import datetime
import hashlib
import io
import json
import os
import re
import shutil
import tarfile
from pathlib import Path
import subprocess
import sys
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
LOCAL = ROOT / '.local/wow-ui-sim'
VERSION = 'v0.1.41'
NAME = f'wow-ui-sim-{VERSION}-forever-windows-x86_64'
SHA256 = '1a051a65eac00f6603e6918403f226100ed9a87d9d8e5f4e6393887722238c9c'
URL = f'https://github.com/Osso/wow-ui-sim/releases/download/{VERSION}/{NAME}.zip'
LINUX = sys.platform.startswith('linux')
if LINUX:
    NAME = f'wow-ui-sim-{VERSION}-forever-linux-x86_64'
    SHA256 = '6958e8c0b6e24d56970637996a5dd4a0c97c39462542b13a673263eec81a8fff'
    URL = f'https://github.com/Osso/wow-ui-sim/releases/download/{VERSION}/{NAME}.tar.gz'
BIN = (Path.home()/'.local/share/sunder-simulator' if LINUX else LOCAL) / VERSION / NAME

def binary(name):
    return BIN / (name if LINUX else name + '.exe')

def stage_tests(run):
    """Disposable addon copy: upstream layout without shipping test files."""
    addons = run/'AddOns'
    shutil.copytree(ROOT/'addon/Sunder', addons/'Sunder')
    shutil.copytree(ROOT/'tests/simulator/suite', addons/'Sunder/tests')
    return addons

def test_summary(output):
    clean = re.sub(r'\x1b\[[0-9;]*m', '', output)
    match = re.search(r'(\d+) tests, (\d+) passed, (\d+) failed', clean)
    return dict(zip(('total','passed','failed'), map(int,match.groups()))) if match else None

def parse_errors(stdout):
    # The final top-level JSON array follows the scenario's console output.
    # A literal [] embedded in a log line must never count as a clean report.
    for start in re.finditer(r'(?m)^[ \t]*\[', stdout):
        try:
            value = json.loads(stdout[start.start():])
        except ValueError:
            continue
        if isinstance(value, list) and all(
            isinstance(e, dict) and isinstance(e.get('message'), str)
            and type(e.get('count')) is int and e['count'] > 0 for e in value
        ):
            return value
    return None

def addon_errors(output):
    """Find callback failures even when run-tests returns a passing summary."""
    clean = re.sub(r'\x1b\[[0-9;]*m', '', output).replace('\\', '/')
    errors = re.findall(r'(?im)^(?:Lua error:|\[exec-lua\] error:)[^\n]*(?:\n(?:stack traceback:|[ \t]+)[^\n]*)*', clean)
    return list(dict.fromkeys(error for error in errors
        if re.search(r'(?i)(?:\[exec-lua\] error:|\baddon=Sunder\b|/Sunder/(?:Sunder|libs|Modules|Components|tests)/|AddOns/Sunder/)', error)))

def added_errors(errors, baseline):
    known = {e['message']: e['count'] for e in baseline}
    return [e for e in errors if e['message'] not in known or e['count'] > known[e['message']]]

def setup():
    LOCAL.mkdir(parents=True, exist_ok=True)
    archive = LOCAL / ('linux-release.tar.gz' if LINUX else 'release.zip')
    data = archive.read_bytes() if archive.exists() else urllib.request.urlopen(URL, timeout=120).read()
    if hashlib.sha256(data).hexdigest() != SHA256:
        raise RuntimeError('Simulator ZIP checksum mismatch; no files extracted.')
    archive.write_bytes(data)
    target = BIN.parent.resolve()
    if LINUX:
        target.mkdir(parents=True, exist_ok=True)
        with tarfile.open(archive) as bundle:
            bundle.extractall(target, filter='data')
        print(f'Installed reference simulator: {BIN}')
        return
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        for entry in z.infolist():
            path = (target / entry.filename).resolve()
            if not path.is_relative_to(target):
                raise RuntimeError('Unsafe simulator archive path')
            if entry.is_dir():
                path.mkdir(parents=True, exist_ok=True)
            else:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(z.read(entry))
    (LOCAL / 'installation.json').write_text(json.dumps(dict(version=VERSION, source=URL, sha256=SHA256), indent=2))
    print(f'Installed reference simulator: {BIN}')

def environment(install):
    env = os.environ.copy()
    # Do not inherit ambient addon/storage selection from unrelated simulator use.
    for key in list(env):
        if key.startswith('WOW_SIM_') or key in ('WOW_DATA_PATH', 'WOW_PRODUCT'):
            del env[key]
    env.update(WOW_INSTALL_PATH=str(install), WOW_SIM_NO_SOUND='1',
               WOW_SIM_NO_SAVED_VARS='1', WOW_SIM_NO_PARTY='1')
    return env

def command(action, session, scenario, addons=None):
    args = [str(binary('wow-sim')), '--allow-ui-version-mismatch', '--no-saved-vars',
            '--session-wtf-path', str(session),
            '--addons-path', str(addons or ROOT / 'addon')]
    if action == 'tests':
        return args + ['run-tests', 'Sunder']
    if action == 'baseline':
        args += ['--no-addons']
    else:
        args += ['--exec-lua', '@' + str(ROOT / 'tests/simulator' / (scenario + '.lua'))]
    if action == 'screenshot':
        args += ['--delay', '2000', 'screenshot', '--png', '--width', '1600', '--height', '1000', '-o', str(session.parent / 'preview.png')]
    elif action != 'gui':
        args += ['--delay', '2000', 'lua-errors']
    else:
        args += ['--window-size', '1600x1000']
    return args

def main():
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8', errors='replace')
        sys.stderr.reconfigure(encoding='utf-8', errors='replace')
    if '--wsl' in sys.argv:
        forwarded = [a for a in sys.argv[1:] if a != '--wsl']
        script = subprocess.check_output(['wsl','-d','Ubuntu-26.04','-u','sunderdev','--','wslpath','-a',str(Path(__file__).resolve())], text=True).strip()
        return subprocess.call(['wsl','-d','Ubuntu-26.04','-u','sunderdev','--','python3',script,*forwarded])
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['setup', 'sync', 'baseline', 'smoke', 'tests', 'screenshot', 'gui', 'status', 'inspect'])
    parser.add_argument('--scenario', choices=['startup', 'dungeon', 'auctions', 'stun_meters', 'chat_opacity', 'whitelist'], default='startup')
    parser.add_argument('--install', type=Path, default=Path('/mnt/c/Program Files (x86)/World of Warcraft' if LINUX else r'C:\Program Files (x86)\World of Warcraft'))
    parser.add_argument('--timeout', type=int, default=180)
    parser.add_argument('--baseline', type=Path, help='Compare smoke diagnostics against a previous baseline result.json; raw errors remain recorded.')
    args = parser.parse_args()
    if args.action == 'inspect':
        if not LINUX:
            parser.error('Live inspection requires --wsl; Windows v0.1.41 has no live IPC.')
        info = json.loads((LOCAL/'latest-gui.json').read_text())
        listing = subprocess.check_output([str(binary('wow-cli')), 'lua', '--list'], text=True)
        sockets = re.findall(r'/tmp/wow-lua-\d+\.sock', listing)
        if info.get('platform') != 'linux' or sockets != [f"/tmp/wow-lua-{info['pid']}.sock"]:
            parser.error('Expected only the latest isolated Linux simulator to be running; close other simulator sessions first.')
        return subprocess.call([str(binary('wow-cli')), 'lua', '--file', str(ROOT/'tests/simulator/inspect.lua')])
    if args.action == 'setup':
        setup(); return 0
    if args.action == 'status':
        info = json.loads((LOCAL / 'latest-gui.json').read_text())
        run = Path(info['run'])
        print(f"Latest simulator PID: {info['pid']}; log folder: {run}")
        for name in ('stdout.log', 'stderr.log'):
            print(f'--- {name} ---')
            print('\n'.join((run / name).read_text(encoding='utf-8', errors='replace').splitlines()[-30:]))
        return 0
    if not binary('wow-sim').exists():
        parser.error('Run tools/simulator.py setup first.')
    if not (args.install / 'Data/data').is_dir():
        parser.error('--install must name the WoW root containing Data/data.')
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    run = LOCAL / 'runs' / f'{stamp}-{"linux" if LINUX else "windows"}-{args.action}-{args.scenario}'
    session = run / 'WTF'
    session.mkdir(parents=True)
    env = environment(args.install)
    env['WOW_SIM_STORAGE_DIR'] = str(session)
    staging = Path.home()/'.cache/sunder-simulator/test-runs'/run.name if LINUX else run
    addons = stage_tests(staging) if args.action == 'tests' else ROOT/'addon'
    cmd = ([str(binary('wow-cli')), 'casc', 'sync-blizzard-ui', '--allow-ui-version-mismatch']
           if args.action == 'sync' else command(args.action, session, args.scenario, addons))
    record = dict(version=VERSION, command=cmd, session=str(session),
                  source_addons=str(ROOT / 'addon'), runtime_addons=str(addons), platform=sys.platform, real_saved_variables_loaded=False,
                  ui_version_mismatch_allowed=True, native_validation=False)
    (run / 'run.json').write_text(json.dumps(record, indent=2))
    print(f'Simulator run: {run}', flush=True)
    with (run / 'stdout.log').open('w', encoding='utf-8') as out, (run / 'stderr.log').open('w', encoding='utf-8') as err:
        proc = subprocess.Popen(cmd, cwd=BIN, env=env, stdout=out, stderr=err,
                                start_new_session=LINUX and args.action == 'gui',
                                creationflags=subprocess.CREATE_NO_WINDOW if os.name == 'nt' else 0)
        if args.action == 'gui':
            record['pid'] = proc.pid
            (run / 'run.json').write_text(json.dumps(record, indent=2))
            (LOCAL / 'latest-gui.json').write_text(json.dumps(record | {'run': str(run)}, indent=2))
            print(f'Opened isolated simulator, PID {proc.pid}. Logs remain in this run folder.')
            return 0
        try:
            code = proc.wait(timeout=args.timeout)
        except subprocess.TimeoutExpired:
            proc.kill(); proc.wait(); code = 124
    stdout = (run / 'stdout.log').read_text(encoding='utf-8', errors='replace')
    stderr = (run / 'stderr.log').read_text(encoding='utf-8', errors='replace')
    # Preserve raw diagnostics. A simulator process can exit zero despite Lua errors.
    record['exit_code'] = code
    errors = parse_errors(stdout)
    record['addon_errors'] = addon_errors(stdout + '\n' + stderr)
    record['lua_errors'] = errors
    record['scenario_completed'] = 'SUNDER_SIM_PASS' in stdout or 'SUNDER_SIM_PASS' in stderr
    if args.action == 'tests':
        record['test_summary'] = test_summary(stdout + '\n' + stderr)
    if args.baseline:
        baseline = json.loads(args.baseline.read_text())
        if not baseline.get('lua_errors') or baseline.get('version') != VERSION or baseline.get('platform', 'win32') != sys.platform or '--no-addons' not in baseline.get('command', []):
            raise RuntimeError('Expected a nonempty no-addons baseline from the same simulator version.')
        record['new_lua_errors'] = added_errors(errors or [], baseline['lua_errors'])
        record['baseline'] = str(args.baseline.resolve())
    (run / 'result.json').write_text(json.dumps(record, indent=2))
    (LOCAL / ('latest-' + args.action + '.json')).write_text(json.dumps(record | {'run': str(run)}, indent=2))
    print(stdout[-6000:])
    if record['addon_errors']:
        print(f"Sunder Lua errors in {run}. First failure follows.")
        print(record['addon_errors'][0][:1500])
        return 1
    if args.action == 'tests':
        print(stderr[-6000:])
        summary = record['test_summary']
        print('Named tests include Sunder callback errors. Check other Lua diagnostics separately against a baseline.')
        return 0 if code == 0 and summary and summary['total'] == summary['passed'] > 0 and summary['failed'] == 0 else 1
    if args.baseline and args.action == 'smoke' and errors is not None and record['scenario_completed'] and not record['new_lua_errors'] and code in (0,1):
        print('Scenario passed with no additional Lua errors. Known simulator baseline errors remain; this is not a clean/native pass.')
        return 0
    if args.action == 'screenshot':
        print('Screenshot captured; inspect logs for simulator errors. This is not a clean/native pass.')
        return 0 if code == 0 and (run / 'preview.png').is_file() else 1
    if code or errors or (args.action == 'smoke' and not record['scenario_completed']):
        print(stderr[-3000:]); print('Simulator check did not pass; inspect result.json and raw logs.')
        return 1
    if args.action in ('baseline', 'smoke') and errors is None:
        print('No parseable Lua error report; cannot mark this check passed.'); return 1
    print('Simulator check passed (not native-client validation).')
    return 0

if __name__ == '__main__':
    sys.exit(main())
