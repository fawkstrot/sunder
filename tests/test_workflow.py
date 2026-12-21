"""Exercise real deploy, rollback and packaging in a disposable repository."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import zipfile

spec = importlib.util.spec_from_file_location('sunder_tools', Path(__file__).parents[1] / 'tools/sunder.py')
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)

with tempfile.TemporaryDirectory(prefix='workflow-test-') as temp:
    # All writable paths and the nested install's test suite are disposable.
    tool.ROOT = repo = Path(temp)
    tool.REGRESSIONS = ()
    tool.TOOLING = ('test_gate.py',)
    (repo / 'tests').mkdir()
    (repo / 'tests/test_gate.py').write_text("from pathlib import Path; Path('checked').touch()")
    root = repo / 'Interface/AddOns'
    for name in ('Sunder', 'ROTBOTForever'):
        (root / name).mkdir(parents=True)
        (root / name / 'original.txt').write_text(name)
    saved = repo / 'WTF/account.lua'
    saved.parent.mkdir()
    saved.write_bytes(b'private fixture unchanged')
    tool.deploy(root)
    assert (repo / 'checked').exists()
    backup = Path(json.loads((repo / '.local/last-deploy.json').read_text(encoding='utf-8'))['backup'])
    assert backup.parent == repo / '.local/backups'
    assert (root / 'Sunder/Sunder.toc').exists() and not (root / 'ROTBOTForever/original.txt').exists()
    assert not list((root / 'ROTBOTForever').glob('*.lua'))
    assert saved.read_bytes() == b'private fixture unchanged'

    # Use the hash-verified temporary installation as a frozen source for
    # both builds so edits during packaging cannot affect reproducibility.
    tool.ADDON = root / 'Sunder'
    tool.COMPAT = root / 'ROTBOTForever'
    dist = repo / 'dist'
    tool.package()
    first = {p.name: tool.digest(p) for p in dist.glob('*.zip')}
    assert len(first) == 2 and (dist / 'Sunder-files.sha256.json').is_file()
    tool.package()
    assert first == {p.name: tool.digest(p) for p in dist.glob('*.zip')}
    manifest = json.loads((dist / 'Sunder-files.sha256.json').read_text(encoding='utf-8'))
    for path in dist.glob('*.zip'):
        with zipfile.ZipFile(path) as z:
            names=z.namelist();roots={name.split('/')[0] for name in names}
            assert roots==({'Sunder','ROTBOTForever'} if '-upgrade' in path.name else {'Sunder'})
            assert 'Sunder/Bindings.xml' in names,'Auto-loaded bindings missing from package'
            packaged = {name.removeprefix('Sunder/'): hashlib.sha256(z.read(name)).hexdigest()
                        for name in names if name.startswith('Sunder/')}
            assert packaged == manifest, "ZIP and file manifest disagree"
            assert 'Sunder/Sunder.toc' in names and not any('/tests/' in n or '/.local/' in n for n in names)
            if '-upgrade' in path.name:assert [n for n in names if n.startswith('ROTBOTForever/')]==['ROTBOTForever/ROTBOTForever.toc']

    # A developer saved a file while tests ran. The verified source must
    # still be the one under review before either installed folder is touched.
    another = repo / 'other/Interface/AddOns'
    another.mkdir(parents=True)
    marker = repo / '.local/last-deploy.json'
    previous = marker.read_bytes()
    (repo / 'tests/test_gate.py').write_text(
        "from pathlib import Path\n"
        "Path('Interface/AddOns/Sunder/Sunder/init.lua').write_text('-- changed after check')\n"
    )
    try:
        tool.deploy(another)
    except RuntimeError as error:
        assert 'changed' in str(error).lower(), error
    else:
        raise AssertionError('Installed an edit that the passing test never checked')
    assert not list(another.iterdir()) and marker.read_bytes() == previous
    assert list(backup.parent.iterdir()) == [backup]

    orphan = tool.ADDON / 'Sunder/Modules/UnloadedFixture.lua'
    orphan.write_text('local unloaded = true')
    try:
        tool.check()
    except AssertionError as error:
        assert 'UnloadedFixture.lua' in str(error), error
    else:
        raise AssertionError('Manifest check accepted an unreferenced first-party Lua file')

    tool.restore(backup)
    assert (root / 'Sunder/original.txt').read_text() == 'Sunder'
    assert (root / 'ROTBOTForever/original.txt').read_text() == 'ROTBOTForever'
    assert not orphan.exists()
    assert saved.read_bytes() == b'private fixture unchanged'
print('Workflow passed: temporary-target deploy/hash verification, metadata-only legacy replacement, rollback, untouched saved-data fixture and deterministic clean/upgrade packages.')
