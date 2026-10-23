"""Content recovery regressions: refuse bad paths and false download readiness."""
import hashlib
import io
import unittest
import zipfile
from audit_original_startup import catalogue, compare_candidates, safe_logical
from pathlib import Path
from tempfile import TemporaryDirectory


class OriginalContentTests(unittest.TestCase):
    def run_catalogue(self, payloads, size=4, digest=None, **extra):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as archive:
            for name, data in payloads.items():
                archive.writestr(name, data)
        manifest = {'assets': {'ui/test.csb': dict(size=size,
            md5=digest or hashlib.md5(b'good').hexdigest(), **extra)}}
        with zipfile.ZipFile(stream) as archive:
            return catalogue(archive, manifest, {})[0]

    def test_language_mismatch_falls_back_to_hash_matching_default(self):
        row = self.run_catalogue({'assets/en/ui/test.csb': b'bad!',
                                 'assets/ui/test.csb': b'good'})
        self.assertEqual(row['status'], 'verified')
        self.assertEqual(row['source'], 'assets/ui/test.csb')
        self.assertEqual(row['source_sha256'], hashlib.sha256(b'good').hexdigest())

    def test_download_state_does_not_prove_payload_exists(self):
        self.assertEqual(self.run_catalogue({}, downloadState=2)['status'], 'missing')

    def test_present_but_wrong_content_is_not_download_ready(self):
        row = self.run_catalogue({'assets/en/ui/test.csb': b'bad!'})
        self.assertEqual(row['status'], 'mismatch')
        self.assertIsNone(row['source'])

    def test_matching_digest_requires_matching_size(self):
        self.assertEqual(self.run_catalogue({'assets/ui/test.csb': b'good'}, size=5)['status'], 'mismatch')

    def test_reject_path_escape_and_windows_paths(self):
        for path in ['../x', '/x', 'a/../x', 'C:/x', 'a\\x', 'a//x', 'a/./x', 'a\0x']:
            with self.subTest(path=path), self.assertRaises(ValueError):
                safe_logical(path)

    def test_reject_malformed_digest(self):
        with self.assertRaises(ValueError):
            self.run_catalogue({}, digest='not-a-digest')

    def test_candidate_directory_never_promotes_changed_master(self):
        with TemporaryDirectory() as directory:
            path = Path(directory)
            (path / 'tutorial.bin').write_bytes(b'new')
            rows = [dict(logical='data/tutorial.bin', expected_size=3,
                         expected_md5=hashlib.md5(b'old').hexdigest())]
            result = compare_candidates(rows, path)
            self.assertFalse(result[0]['exact_match'])
            self.assertEqual((path / 'tutorial.bin').read_bytes(), b'new')


if __name__ == '__main__':
    unittest.main()
