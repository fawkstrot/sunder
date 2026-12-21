"""Release safety checks; no network requests or real uploads."""
from pathlib import Path
import importlib.util, json, hashlib, tempfile, unittest
from unittest.mock import patch, MagicMock
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('release_tools',ROOT/'tools/release.py')
release=importlib.util.module_from_spec(spec);spec.loader.exec_module(release)
class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.repo = Path(self.enterContext(tempfile.TemporaryDirectory(prefix='release-test-')))
        (self.repo / 'release.json').write_bytes((ROOT / 'release.json').read_bytes())
        self.enterContext(patch.object(release, 'ROOT', self.repo))
        self.enterContext(patch.object(release.tools, 'ROOT', self.repo))

    def test_notes_and_preparation(self):
        with patch.object(release.urllib.request,'build_opener',side_effect=AssertionError('No network during preparation')):
            metadata,archive,config=release.prepare('v'+release.tools.version())
        self.assertEqual(config['curseforgeProjectId'],1798860)
        self.assertEqual(archive.name,'Sunder-'+release.tools.version()+'.zip')
        self.assertEqual(metadata['changelog'],release.notes(release.tools.version()))
        self.assertEqual(metadata['releaseType'],release.release_type(release.tools.version()))
        self.assertNotIn('Record player-facing',metadata['changelog'])
        self.assertNotIn('# 0.9.10',metadata['changelog'])
        self.assertEqual(archive.parent, self.repo / 'dist')
        manifest=json.loads((self.repo/'dist/release-manifest.json').read_text())
        self.assertEqual(manifest['sha256'],hashlib.sha256(archive.read_bytes()).hexdigest())
        self.assertEqual(manifest['releaseType'],metadata['releaseType'])
    def test_release_types_and_explicit_guard(self):
        for version,kind in [('0.10.0-alpha.1','alpha'),('0.10.0-beta.2','beta'),('0.10.0-rc.1','beta'),('0.10.0','release')]:
            self.assertEqual(release.release_type(version),kind)
        for version in ['0.10.0-preview','0.10.0-alpha','0.10.0-alpha.1-junk']:
            with self.assertRaises(ValueError):release.release_type(version)
        wrong='release' if release.release_type(release.tools.version())=='alpha' else 'alpha'
        with patch.object(release.tools,'package',side_effect=AssertionError('Mismatch must stop before packaging')),self.assertRaises(ValueError):
            release.prepare('v'+release.tools.version(),wrong)
    def test_version_guards(self):
        with self.assertRaises(ValueError):release.prepare('v0.0.0')
        with self.assertRaises(ValueError):release.notes('0.0.0')
    def assert_publish_blocked(self, git_results, message, *, token=True):
        environment = {'CURSEFORGE_API_TOKEN': 'fixture-not-a-secret'} if token else {}
        with (patch.object(release.subprocess, 'check_output', side_effect=git_results),
              patch.dict(release.os.environ, environment, clear=True),
              patch.object(release, 'prepare', side_effect=AssertionError('Guard must run before preparation')),
              patch.object(release.urllib.request, 'build_opener', side_effect=AssertionError('No network')),
              self.assertRaisesRegex(ValueError, message)):
            release.publish('v' + release.tools.version(), [1])

    def test_dirty_publish_blocked(self):
        self.assert_publish_blocked([' M file', 'abc', 'abc'], 'Commit the working tree')

    def test_different_tag_blocked(self):
        self.assert_publish_blocked(['', 'abc', 'def'], 'Checkout the release tag')

    def test_missing_token_blocked(self):
        self.assert_publish_blocked(['', 'abc', 'abc'], 'Set the CURSEFORGE_API_TOKEN', token=False)

    def test_missing_versions_blocked(self):
        with (patch.object(release.subprocess, 'check_output', side_effect=['', 'abc', 'abc']),
              patch.dict(release.os.environ, {'CURSEFORGE_API_TOKEN': 'fixture-not-a-secret'}, clear=True),
              patch.object(release, 'prepare', return_value=({}, None, {'gameVersionIds': []})),
              patch.object(release.urllib.request, 'build_opener', side_effect=AssertionError('Must not upload')),
              self.assertRaisesRegex(ValueError, 'Choose supported game-version names')):
            release.publish('v' + release.tools.version(), [])

    def test_live_version_lookup(self):
        response=MagicMock()
        response.__enter__.return_value.read.return_value=b'[{"id":9876,"name":"1.60.1"},{"id":9999,"name":"12.0.0"}]'
        opener=MagicMock();opener.open.return_value=response
        with patch.object(release.urllib.request,'build_opener',return_value=opener):
            self.assertEqual(release.resolve_versions(['1.60.1'],'fixture'),[9876])
            with self.assertRaises(ValueError):release.resolve_versions(['1.60.2'],'fixture')
        request=opener.open.call_args.args[0]
        self.assertNotIn('fixture',request.full_url)
    def test_ambiguous_version_rejected(self):
        response=MagicMock()
        response.__enter__.return_value.read.return_value=b'[{"id":1,"name":"1.60.1"},{"id":2,"name":"1.60.1"}]'
        opener=MagicMock();opener.open.return_value=response
        with patch.object(release.urllib.request,'build_opener',return_value=opener),self.assertRaises(ValueError):
            release.resolve_versions(['1.60.1'],'fixture')
if __name__=='__main__':unittest.main()
