import plistlib
from pathlib import Path
import tempfile
import unittest
import zipfile
from tools.audit_ios_startup_dependencies import audit, logical, ROOT


class StartupDependencyTests(unittest.TestCase):
    def inspect(self, files):
        with tempfile.TemporaryDirectory(prefix='saomd-ui-audit-') as temp:
            ipa = Path(temp) / 'fixture.ipa'
            with zipfile.ZipFile(ipa, 'w') as archive:
                for name, data in files.items():
                    archive.writestr(ROOT + name, data)
            return audit(ipa, seeds=('ui/start.csb',))

    def fixture(self):
        return {
            'ui/start.csb': b'ui/atlas.plist\0ui/button.png\0fonts/count.fnt\0',
            'ui/atlas.plist': plistlib.dumps({'frames': {'ui/button.png': {}},
                                            'metadata': {'textureFileName': 'sheet.png'}}),
            'ui/sheet.png': b'synthetic texture',
            'fonts/count.fnt': b'page id=0 file="count.png"',
            'fonts/count.png': b'synthetic font page',
        }

    def test_atlas_frame_is_not_a_missing_loose_png(self):
        report = self.inspect(self.fixture())
        self.assertTrue(report['static_dependencies_complete'])
        self.assertEqual(report['atlas_frames']['ui/button.png']['texture'], 'ui/sheet.png')
        self.assertEqual(len(report['files']), 5)
        self.assertFalse(report['complete_native_release'])
        self.assertFalse(report['accounts_or_formations_accessed'])

    def test_missing_atlas_texture_cannot_be_approved(self):
        files = self.fixture()
        del files['ui/sheet.png']
        report = self.inspect(files)
        self.assertFalse(report['static_dependencies_complete'])
        self.assertIn('ui/button.png', report['unresolved'])
        self.assertIn('ui/sheet.png', report['unresolved'])

    def test_missing_font_page_is_required(self):
        files = self.fixture()
        del files['fonts/count.png']
        self.assertIn('fonts/count.png', self.inspect(files)['unresolved'])

    def test_ambiguous_atlas_frame_rejected(self):
        files = self.fixture()
        files['ui/start.csb'] += b'ui/other.plist\0'
        files['ui/other.plist'] = plistlib.dumps({'frames': {'ui/button.png': {}},
                                                'metadata': {'textureFileName': 'other.png'}})
        with self.assertRaises(ValueError):
            self.inspect(files)

    def test_archive_paths_cannot_target_account_files(self):
        for name in ('../save', 'ui/../save', '/ui/start.csb', 'ui//start.csb',
                     'data/user.bin', 'ui/a%20b', 'ui/a?x', 'ui/a\\b'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                logical(name)

    def test_texture_path_traversal_rejected(self):
        files = self.fixture()
        files['ui/atlas.plist'] = plistlib.dumps({'metadata': {'textureFileName': '../save'}})
        with self.assertRaises(ValueError):
            self.inspect(files)


if __name__ == '__main__':
    unittest.main()
