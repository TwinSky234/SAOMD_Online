import contextlib
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from ios_ipa_update import apply, build, build_replacements


class UpdateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.base, self.target, self.patch = [self.root / n for n in ('base.ipa', 'target.ipa', 'update.zip')]
        self.resource = bytes(range(256)) * 1000
        with zipfile.ZipFile(self.base, 'w') as z:
            z.writestr('Payload/Game.app/resource', self.resource)
            z.writestr('Payload/Game.app/Info.plist', b'version7')
            z.writestr('Payload/Game.app/bridge', b'old-code')
            z.writestr('Payload/Game.app/removed', b'old')
        with zipfile.ZipFile(self.target, 'w') as z:
            z.writestr('Payload/Game.app/resource', self.resource)
            z.writestr('Payload/Game.app/Info.plist', b'version8')
            z.writestr('Payload/Game.app/bridge', b'new-code')
            z.writestr('Payload/Game.app/added', b'new')
        self.original = self.base.read_bytes()
        build(self.base, self.target, self.patch)

    def test_changed_files_only_and_complete_rebuild(self):
        out = self.root / 'rebuilt.ipa'
        with zipfile.ZipFile(self.patch) as z:
            m = json.loads(z.read('update.json'))
            self.assertNotIn('Payload/Game.app/resource', m['changed'])
        with contextlib.redirect_stdout(io.StringIO()):
            result = apply(self.base, self.patch, out)
        self.assertTrue(result['signing_required'])
        self.assertFalse(result['incremental_device_install'])
        with zipfile.ZipFile(out) as got, zipfile.ZipFile(self.target) as expected:
            self.assertEqual(got.namelist(), expected.namelist())
            for n in got.namelist():
                self.assertEqual(got.read(n), expected.read(n))
        self.assertEqual(self.base.read_bytes(), self.original)

    def test_wrong_base_refused_before_output(self):
        other = self.root / 'wrong.ipa'
        other.write_bytes(self.target.read_bytes())
        out = self.root / 'refused.ipa'
        with self.assertRaisesRegex(ValueError, 'exact original'):
            apply(other, self.patch, out)
        self.assertFalse(out.exists())

    def test_compiled_replacements_reuse_original_resource_bytes(self):
        patch, out = self.root / 'compiled.zip', self.root / 'compiled.ipa'
        build_replacements(self.base, {'Payload/Game.app/bridge': b'compiled-native-update'}, patch)
        with contextlib.redirect_stdout(io.StringIO()):
            apply(self.base, patch, out)
        with zipfile.ZipFile(out) as z:
            self.assertEqual(z.read('Payload/Game.app/bridge'), b'compiled-native-update')
            self.assertEqual(z.read('Payload/Game.app/resource'), self.resource)
        self.assertEqual(self.base.read_bytes(), self.original)

    def test_existing_output_and_original_cannot_be_overwritten(self):
        with self.assertRaisesRegex(ValueError, 'new file'):
            apply(self.base, self.patch, self.base)
        self.assertEqual(self.base.read_bytes(), self.original)

    def test_corrupted_payload_refused(self):
        bad = self.root / 'bad.zip'
        with zipfile.ZipFile(self.patch) as src, zipfile.ZipFile(bad, 'w') as dst:
            for i in src.infolist():
                dst.writestr(i, b'corrupt' if i.filename.startswith('changed/') else src.read(i))
        out = self.root / 'refused.ipa'
        with self.assertRaisesRegex(ValueError, 'checksum'):
            apply(self.base, bad, out)
        self.assertFalse(out.exists())

    def test_traversal_manifest_refused(self):
        bad = self.root / 'unsafe.zip'
        with zipfile.ZipFile(self.patch) as src, zipfile.ZipFile(bad, 'w') as dst:
            for i in src.infolist():
                data = src.read(i)
                if i.filename == 'update.json':
                    m = json.loads(data)
                    m['entries'][0]['name'] = '../outside'
                    data = json.dumps(m).encode()
                dst.writestr(i, data)
        with self.assertRaisesRegex(ValueError, 'Unsafe'):
            apply(self.base, bad, self.root / 'refused.ipa')
        self.assertFalse((self.root.parent / 'outside').exists())


if __name__ == '__main__':
    unittest.main()
