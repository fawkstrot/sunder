"""Sunder local checks, tests, reproducible packaging and backed-up deployment."""
from __future__ import annotations
import argparse, datetime, hashlib, io, json, os, re, shutil, subprocess, sys, time, zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ADDON=ROOT/'addon/Sunder'
COMPAT=ROOT/'compat/ROTBOTForever'
DEFAULT_ADDONS=Path(r'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns')
def version(addon=None):
    data = addon[Path("Sunder.toc")] if addon is not None else (ADDON / "Sunder.toc").read_bytes()
    return re.search(r"^## Version: (.+)$", data.decode("utf-8-sig"), re.M)[1].strip()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def files(root):
    if not root.is_dir():
        raise FileNotFoundError(root)
    return sorted(p for p in root.rglob("*") if p.is_file()
                  and not {"__pycache__", "tests"}.intersection(p.relative_to(root).parts))


def snapshot():
    """Stage the small installable trees in memory for this invocation only."""
    return {root.name: {p.relative_to(root): p.read_bytes() for p in files(root)}
            for root in (ADDON, COMPAT)}


def check():
    if not __debug__:
        raise RuntimeError("Run without Python optimization so validation assertions are active.")
    import xml.etree.ElementTree as ET
    from lupa.lua51 import LuaRuntime
    from PIL import Image

    source = snapshot()
    addon = source["Sunder"]
    loader = source["ROTBOTForever"]
    assert set(loader) == {Path("ROTBOTForever.toc")}, "Legacy loader must contain only its TOC"
    metadata = loader[Path("ROTBOTForever.toc")].decode("utf-8-sig")
    assert all(not line.strip() or line.startswith("#") for line in metadata.splitlines()), \
        "Legacy loader must contain metadata only"

    visited = set()

    def resource(path):
        assert path in addon, f"Missing manifest resource: {path}"
        if path in visited:
            return
        visited.add(path)
        if path.suffix.lower() == ".xml":
            for node in ET.fromstring(addon[path]).iter():
                if node.get("file"):
                    resource(path.parent / node.get("file").replace("\\", "/"))

    toc = addon[Path("Sunder.toc")].decode("utf-8-sig")
    for line in toc.splitlines():
        if line.strip() and not line.startswith("#"):
            # WoW loads Bindings.xml with its own parser, outside normal UI XML.
            assert line.strip().lower() != "bindings.xml", "Bindings.xml must not appear in the TOC"
            resource(Path(line.strip().replace("\\", "/")))
    bindings = ET.fromstring(addon[Path("Bindings.xml")])
    assert bindings.tag == "Bindings"
    headers = [node.get("header") for node in bindings if node.get("header")]
    assert len(headers) == len(set(headers)), "Binding headers must be declared once"
    assert {"SUNDER_PROTECT_ITEM", "ROTBOT_FOREVER_PROTECT_ITEM"} <= {node.get("name") for node in bindings}
    assert "## SavedVariables: SunderDB" in toc
    assert Path("Sunder/Migration.lua") in visited

    for name, size in [("SunderIcon", 256), ("SunderMinimap", 64), ("SunderSettings", 512)]:
        data = addon[Path("Media/Brand") / f"{name}.tga"]
        with Image.open(io.BytesIO(data)) as im:
            assert im.size == (size, size) and im.mode == "RGBA"
            if name == "SunderSettings":
                alpha = im.getchannel("A")
                assert alpha.crop((0, 0, size, 8)).getextrema() == (0, 0), "Settings emblem needs a transparent margin"
                assert all(alpha.getpixel(p) == 0 for p in ((18, 192), (494, 192), (95, 410), (420, 410), (256, 504)))
                assert alpha.crop((160, 150, 350, 336)).getextrema() == (255, 255), "Preserve the stone and rune"
                assert sum(alpha.histogram()[1:255]) > size, "Antialias the shield outline"
        assert data[2] == 2, "WoW textures must be uncompressed true-color TGA"

    lua = LuaRuntime()
    compile_lua = lua.eval("function(s,n) local f,e=loadstring(s,n);assert(f,e) end")
    # UTF-8 punctuation misread as Windows-1252. Lua still compiles it.
    damage = re.compile(r"[\u0080-\u009f\ufffd]|\u00e2[\u20ac\u201a]")
    legacy_names = {"Migration.lua", "Config.lua", "ItemProtection.lua", "ProfileTransfer.lua"}
    for path, data in addon.items():
        suffix = path.suffix.lower()
        if suffix not in {".lua", ".toc", ".xml", ".md", ".txt"}:
            continue
        text = data.decode("utf-8-sig")
        damaged = damage.search(text)
        if damaged:
            number = 1 + text.count("\n", 0, damaged.start())
            raise ValueError(f"Damaged text encoding in {path}:{number}")
        if suffix == ".lua":
            compile_lua(text, str(path))
            if path.parts[0] == "Sunder":
                assert path in visited, f"First-party Lua missing from the manifest: {path}"
                if path.name not in legacy_names:
                    assert not re.search(r"rotbot|runestone", text, re.I), f"Unexpected legacy branding: {path}"
    print(f"Check passed: Lua 5.1 syntax, {len(visited)} manifest resources, loader and branded textures.")
    return source


# These are entry points. Nested historical scenarios share their parent's Lua
# state and must stay in that process. Schedule the longest chain first.
REGRESSIONS = (
    'work/test_favorites095.py', 'work/test_guild_chat.py', 'work/test_party_chat.py',
    'work/test_chat_spacing097.py', 'work/test_nameplates.py', 'work/test_fonts.py',
    'work/test_fishing.py', 'work/test_chat_input.py', 'work/test_global_appearance.py',
    'work/test_archive.py', 'work/test_message_search.py', 'work/test_bank_sort098.py',
    'work/test_edit_registration0910.py', 'work/test_settings094.py', 'work/test_item_clicks093.py',
    'work/sunder-tests/test_editors_bounds.py', 'work/test_auction_model.py', 'work/test_auction_reader.py',
    'work/test_auction_ledger.py', 'work/test_auction_refresh.py', 'work/test_auction_trades.py',
    'work/test_auction_receipts.py', 'work/test_auctions.py', 'work/test_stun_meters.py',
    'work/test_stun_meters_view.py', 'work/test_stun_meters_nameplates.py',
    'work/test_chat_window_opacity.py', 'work/test_group_access.py', 'work/test_entry_points.py',
    'work/test_sunder_platform.py',
    'work/test_trade_board.py', 'work/test_trade_channel.py', 'work/test_trade_room.py',
    'work/test_trade_view.py', 'work/test_guild_overview.py', 'work/test_guild_return.py',
    'work/test_trade_entry.py', 'work/test_trade_tools.py',
    'work/test_trade_arrival.py', 'work/test_trade_guild.py', 'work/test_trade_actions.py',
    'work/test_guild_visits.py', 'work/test_guild_activity.py',
)
TOOLING = ('test_migration.py', 'test_workflow.py', 'test_release.py', 'test_simulator.py', 'test_runner.py',
           'test_hillclimb.py')
DEFAULT_JOBS = min(4, os.cpu_count() or 1)


def select_tests(focus):
    cases = TOOLING + REGRESSIONS
    if not focus:
        return cases
    selected = set()
    for name in focus:
        matches = []
        for case in cases:
            path = Path(case)
            if name in (case, path.name, path.stem, path.stem.removeprefix('test_')):
                matches.append(case)
        if len(matches) != 1:
            raise ValueError(f'Unknown or ambiguous test {name!r}. Use test --list for available roots.')
        selected.add(matches[0])
    return tuple(case for case in cases if case in selected)


def run_test(case):
    start = time.perf_counter()
    env = dict(os.environ, SUNDER_ADDON_ROOT=str(ADDON), PYTHONDONTWRITEBYTECODE='1', PYTHONIOENCODING='utf-8')
    if case in REGRESSIONS:
        cwd = ROOT / 'tests/regression'
        command = [sys.executable, '-c',
                   "import os,runpy,sys;runpy.run_path(sys.argv[1],init_globals={'os':os},run_name='__main__')", case]
    else:
        cwd = ROOT
        command = [sys.executable, str(ROOT / 'tests' / case)]
    result = subprocess.run(command, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, encoding='utf-8', errors='replace')
    return result, time.perf_counter() - start


def tests(cases=None, jobs=DEFAULT_JOBS):
    start = time.perf_counter()
    source = check()
    if cases is None:
        cases = select_tests(None)
    failures = []
    workers = min(jobs, len(cases))
    print(f'Running {len(cases)} roots with {workers} worker(s).', flush=True)
    with ThreadPoolExecutor(max_workers=workers) as pool:
        # map keeps output stable and waits for all roots, even after a failure.
        for case, (result, elapsed) in zip(cases, pool.map(run_test, cases)):
            status = 'FAIL' if result.returncode else 'PASS'
            print(f'{status} {case} ({elapsed:.2f}s)', flush=True)
            if result.returncode:
                failures.append(case)
                print(result.stdout, flush=True)
            else:
                for line in result.stdout.splitlines():
                    if line.startswith(('PASS optional ', 'SKIP ')):
                        print(f'  {line}', flush=True)
    print(f'{len(cases) - len(failures)}/{len(cases)} roots passed in {time.perf_counter() - start:.2f}s.')
    if failures:
        raise RuntimeError('Failed tests: ' + ', '.join(failures))
    return source


def file_hashes(tree):
    return {path.as_posix(): hashlib.sha256(data).hexdigest() for path, data in tree.items()}


def package():
    source = check()
    release = version(source["Sunder"])
    out = ROOT / "dist"
    out.mkdir(exist_ok=True)
    for suffix, roots in [("", ("Sunder",)), ("-upgrade", _NAMES)]:
        dest = out / f"Sunder-{release}{suffix}.zip"
        with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for name in roots:
                for path, data in source[name].items():
                    info = zipfile.ZipInfo(f"{name}/{path.as_posix()}", date_time=(2026, 1, 1, 0, 0, 0))
                    info.compress_type = zipfile.ZIP_DEFLATED
                    info.external_attr = 0o100644 << 16
                    z.writestr(info, data)
        print(f"Packaged {dest.name}  SHA256 {digest(dest)}")
    manifest = file_hashes(source["Sunder"])
    (out / "Sunder-files.sha256.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def addon_path(value):
    root=Path(value).expanduser().resolve()
    if not root.is_dir() or root.name.lower()!='addons':raise ValueError('Select the existing Interface/AddOns directory.')
    return root
_NAMES=('Sunder','ROTBOTForever')
def safe_child(root,name):
    if name not in _NAMES:raise ValueError('Unexpected addon directory')
    p=root/name
    if p.is_symlink() or p.resolve().parent!=root.resolve():raise ValueError('Addon target escaped the selected directory')
    if p.exists() and not p.is_dir():raise ValueError(f'Addon target is not a directory: {p}')
    return p
def deploy(root, dry=False):
    source = check() if dry else tests()
    root = addon_path(root)
    for name in _NAMES:
        safe_child(root, name)
    if dry:
        print(f"Would deploy {ADDON} to {root / 'Sunder'} and replace ROTBOTForever with its data-only loader. "
              "SavedVariables stay untouched. Installation will run the complete suite.")
        return
    # No persistent test cache. Never replace installed files with edits made
    # while the suite ran. Install only the original, checked byte sequences.
    if source != snapshot():
        raise RuntimeError("Source changed while testing. Run deploy again with a stable working tree.")
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    backup = ROOT / ".local/backups" / stamp
    backup.mkdir(parents=True)
    state = {"addons": str(root), "version": version(source["Sunder"]), "folders": {}}
    for name in _NAMES:
        target = safe_child(root, name)
        state["folders"][name] = target.exists()
        if target.exists():
            shutil.copytree(target, backup / name)
    (backup / "deployment.json").write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")
    try:
        for name in _NAMES:
            target = safe_child(root, name)
            if target.exists():
                shutil.rmtree(target)
            target.mkdir()
            created = {target}
            for path, data in source[name].items():
                dest = target / path
                if dest.parent not in created:
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    created.add(dest.parent)
                dest.write_bytes(data)
        for name in _NAMES:
            target = safe_child(root, name)
            installed = {p.relative_to(target).as_posix(): digest(p) for p in files(target)}
            if installed != file_hashes(source[name]):
                raise RuntimeError(f"Installed {name} failed hash verification")
    except Exception:
        restore(backup, root)
        raise
    receipt = {"backup": str(backup), "addons": str(root)}
    (ROOT / ".local/last-deploy.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(f"Deployed Sunder {state['version']}; all installed files verified. Backup: {backup.name}. SavedVariables untouched.")


def restore(backup,root=None):
    backup=Path(backup).resolve();base=(ROOT/'.local/backups').resolve()
    if backup.parent!=base:raise ValueError('Rollback must name a backup created by this repository.')
    state=json.loads((backup/'deployment.json').read_text(encoding='utf-8'));root=addon_path(root or state['addons'])
    for name in _NAMES:
        target=safe_child(root,name)
        if target.exists():shutil.rmtree(target)
        if state['folders'][name]:shutil.copytree(backup/name,target)
    print('Restored addon folders from deployment backup; SavedVariables untouched.')
def main():
    parser=argparse.ArgumentParser(description=__doc__);sub=parser.add_subparsers(dest='command',required=True)
    for command in ('check','package'):sub.add_parser(command)
    t=sub.add_parser('test')
    t.add_argument('--focus',action='extend',nargs='+',metavar='NAME',help='Run exact root names, e.g. fonts guild_chat.')
    t.add_argument('--jobs',type=int,choices=range(1,9),default=DEFAULT_JOBS,help='Concurrent test processes (default up to 4).')
    t.add_argument('--list',action='store_true',help='List test roots without running them.')
    d=sub.add_parser('deploy');d.add_argument('--addons',default=str(DEFAULT_ADDONS));d.add_argument('--dry-run',action='store_true')
    r=sub.add_parser('rollback');r.add_argument('--backup');r.add_argument('--addons')
    args=parser.parse_args()
    if args.command=='check':check()
    elif args.command=='test':
        try:cases=select_tests(args.focus)
        except ValueError as error:t.error(str(error))
        if args.list:print(*cases,sep='\n')
        else:tests(cases,args.jobs)
    elif args.command=='package':package()
    elif args.command=='deploy':deploy(args.addons,args.dry_run)
    else:
        backup=args.backup or json.loads((ROOT/'.local/last-deploy.json').read_text())['backup'];restore(backup,args.addons)
if __name__=='__main__':main()
