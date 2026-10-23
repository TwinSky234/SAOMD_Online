import hashlib
from http.server import ThreadingHTTPServer
import io
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen
import zipfile

from ccz import decode, encode_for_recovery
from recover_original_resources import Recovery
from original_resource_mirror import OriginalResources, make_handler, remote_index
from prepare_original_startup_bundle import prepare


def target(raw=b'original', logical='data/tutorial.bin'):
    return dict(manifest='project.manifest', logical=logical, expected_size=len(raw),
                expected_md5=hashlib.md5(raw).hexdigest(), status='missing',
                category=1, subcategory=1003)


class RecoveryTests(unittest.TestCase):
    def test_only_exact_content_publishes(self):
        with TemporaryDirectory() as directory:
            recovery = Recovery([target()], Path(directory))
            recovery.consume(io.BytesIO(b'changed!'), 8, 'same-filename')
            self.assertEqual(len(recovery.found), 0)
            recovery.consume(io.BytesIO(b'original'), 8, 'different-filename')
            report = recovery.finish()
            self.assertEqual(report['summary']['project.manifest']['recovered'], 1)
            row = report['resources'][0]
            self.assertEqual((Path(directory) / row['object']).read_bytes(), b'original')

    def test_truncated_and_overlong_stream_never_publish(self):
        with TemporaryDirectory() as directory:
            recovery = Recovery([target()], Path(directory))
            for raw in [b'orig', b'original-extra']:
                recovery.consume(io.BytesIO(raw), 8, 'bad-transfer')
            self.assertFalse(recovery.found)
            self.assertEqual(recovery.stats['rejected_sizes'], 2)

    def test_corrupted_existing_content_is_rejected(self):
        with TemporaryDirectory() as directory:
            recovery = Recovery([target()], Path(directory))
            recovery.consume(io.BytesIO(b'original'), 8, 'source')
            row = next(iter(recovery.found.values()))
            (Path(directory) / row['object']).write_bytes(b'changed!')
            with self.assertRaises(ValueError):
                recovery.consume(io.BytesIO(b'original'), 8, 'retry')

    def test_zip_paths_never_become_output_paths(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            archive = root / 'cache.zip'
            with zipfile.ZipFile(archive, 'w') as stream:
                stream.writestr('../../account.json', b'original')
            recovery = Recovery([target()], root / 'out')
            recovery.zip(archive)
            self.assertEqual(len(recovery.found), 1)
            self.assertFalse((root / 'account.json').exists())

    def test_recovery_refuses_game_data_destination(self):
        with self.assertRaises(ValueError):
            Recovery([target()], Path('/sdcard/Android/data/com.bandainamcoent.saomdeu/files'))

    def test_discovery_does_not_authorize_reading_outside_source(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / 'source'
            source.mkdir()
            outside = root / 'private.json'
            outside.write_bytes(b'original')
            index = root / 'index.json'
            index.write_text(json.dumps([dict(size=8, md5=hashlib.md5(b'original').hexdigest(), source=str(outside))]))
            recovery = Recovery([target()], root / 'out')
            with self.assertRaises(ValueError):
                recovery.discovered_files(index, source)

    def test_cczp_round_trip_and_manifest_gate(self):
        for raw in [b'', b'plain master fixture' * 80, bytes(range(256)) * 100]:
            for level in [1, 7, 9]:
                self.assertEqual(decode(encode_for_recovery(raw, level)), raw)
        with TemporaryDirectory() as directory:
            recovery = Recovery([target()], Path(directory))
            packed = encode_for_recovery(b'original')
            recovery.consume(io.BytesIO(packed), len(packed), 'transformed')
            self.assertFalse(recovery.found)  # A valid container alone proves nothing.

    def test_plain_archive_asset_requires_exact_reconstructed_hash(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            raw = b'recovered plaintext fixture' * 100
            expected = encode_for_recovery(raw, 9)
            archive = root / 'assets.apk'
            with zipfile.ZipFile(archive, 'w') as stream:
                stream.writestr('assets/tutorial.bin', raw)
            recovery = Recovery([target(expected)], root / 'out', repack_assets=True)
            recovery.zip(archive)
            row = next(iter(recovery.found.values()))
            self.assertEqual((root / 'out' / row['object']).read_bytes(), expected)
            self.assertIn('CCZp-zlib-', row['source'])


class MirrorTests(unittest.TestCase):
    def setUp(self):
        self.temporary = TemporaryDirectory()
        root = Path(self.temporary.name)
        self.raw = b'original'
        self.sha = hashlib.sha256(self.raw).hexdigest()
        self.object = root / 'object'
        self.object.write_bytes(self.raw)
        self.resources = OriginalResources.__new__(OriginalResources)
        self.resources.rows = {('project.manifest', 'data/tutorial.bin'): target()}
        self.resources.rows[('project.manifest', 'data/tutorial.bin')]['remote_path'] = 'revision/1/./data/tutorial.bin'
        self.resources.remote = remote_index(self.resources.rows)
        self.resources.recovered = {('project.manifest', 'data/tutorial.bin'): (self.object, self.sha)}
        self.server = ThreadingHTTPServer(('127.0.0.1', 0), make_handler(self.resources))
        self.worker = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.worker.start()
        self.url = 'http://127.0.0.1:%s/resource?manifest=project.manifest&path=data/tutorial.bin' % self.server.server_port

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.worker.join()
        self.temporary.cleanup()

    def test_real_http_download_and_resume_reconstruct_same_content(self):
        with urlopen(self.url, timeout=3) as response:
            self.assertEqual(response.read(), self.raw)
            self.assertEqual(response.headers['X-Resource-SHA256'], self.sha)
        parts = []
        for value in ['bytes=0-2', 'bytes=3-']:
            with urlopen(Request(self.url, headers={'Range': value}), timeout=3) as response:
                self.assertEqual(response.status, 206)
                parts.append(response.read())
        self.assertEqual(hashlib.sha256(b''.join(parts)).hexdigest(), self.sha)

    def test_bad_range_is_not_success(self):
        for value in ['bytes=9-', 'bytes=6-2', 'bytes=0-1,4-6']:
            with self.assertRaises(HTTPError) as result:
                urlopen(Request(self.url, headers={'Range': value}), timeout=3)
            self.assertEqual(result.exception.code, 416)

    def test_original_cdn_route_uses_same_verified_bytes_and_resume(self):
        url = 'http://127.0.0.1:%s/assets/en/revision/1/data/tutorial.bin' % self.server.server_port
        with urlopen(Request(url, headers={'Range': 'bytes=3-'}), timeout=3) as response:
            self.assertEqual(response.status, 206)
            self.assertEqual(response.read(), self.raw[3:])
            self.assertEqual(response.headers['X-Resource-SHA256'], self.sha)
        for path in ['/assets/en/revision/1/data/missing.bin', '/assets/en/%2e%2e/object']:
            with self.assertRaises(HTTPError) as result:
                urlopen('http://127.0.0.1:%s%s' % (self.server.server_port, path), timeout=3)
            self.assertEqual(result.exception.code, 404)

    def test_preload_url_aliases_and_conflicting_digest_rejection(self):
        rows = {('project_preload.manifest', 'data/tutorial.bin'): dict(target(), remote_path='preload_package/revision/1/./data/tutorial.bin')}
        routes = remote_index(rows)
        self.assertIn('/assets/en/preload_package/revision/1/data/tutorial.bin', routes)
        self.assertIn('/assets/en/preload_package/preload_package/revision/1/data/tutorial.bin', routes)
        rows[('project.manifest', 'data/other.bin')] = dict(target(), expected_md5='0'*32,
            remote_path='preload_package/revision/1/data/tutorial.bin')
        with self.assertRaises(ValueError):
            remote_index(rows)

    def test_missing_original_resource_is_not_fake_success(self):
        with self.assertRaises(HTTPError) as result:
            urlopen(self.url.replace('tutorial.bin', 'missing.bin'), timeout=3)
        self.assertEqual(result.exception.code, 404)

    def test_changed_file_fails_verification_before_delivery(self):
        self.object.write_bytes(b'changed!')
        with self.assertRaises(HTTPError) as result:
            urlopen(self.url, timeout=3)
        self.assertEqual(result.exception.code, 422)


class StartupStagingTests(unittest.TestCase):
    def test_existing_destination_is_preserved(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            marker = root / 'selected-party.json'
            marker.write_text('{"id":2}')
            with self.assertRaises(FileExistsError):
                prepare(None, root)
            self.assertEqual(marker.read_text(), '{"id":2}')

    def test_missing_files_are_not_claimed_as_restored_tutorial(self):
        class Fixture:
            rows = {('project_preload.manifest', 'ui/example.zip'):
                    dict(expected_size=9, expected_md5='0' * 32)}
            def get(self, *_):
                raise KeyError('missing')
        with TemporaryDirectory() as directory:
            report = prepare(Fixture(), Path(directory) / 'candidate')
            self.assertEqual(len(report['missing_preload_or_core']), 1)
            self.assertFalse(report['full_tutorial_restored'])
            self.assertFalse(report['account_state_changed'])


if __name__ == '__main__':
    unittest.main()
