"""Local, read-only delivery of hash-verified recovered original resources.

This is a recovery/test transport, not the retired server protocol. It never
serves missing content as success or updates account, tutorial or party state.
"""
from __future__ import annotations
import argparse
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import threading
from urllib.parse import parse_qs, urlsplit
import zipfile

from audit_original_startup import safe_logical
from recover_original_resources import load_targets
from saomd240_archive import APK_SHA256


class OriginalResources:
    def __init__(self, apk, stores):
        self.apk = apk
        self.rows = {(r['manifest'], r['logical']): r for r in load_targets(apk)}
        self.recovered = {}
        for root in stores:
            report = json.loads((root / 'recovery.json').read_text(encoding='utf-8'))
            if report.get('apk_sha256') != APK_SHA256 or report.get('scope') != 'exact-original-build510-resource-recovery':
                raise ValueError('recovery belongs to a different source')
            for row in report['resources']:
                key = (row['manifest'], safe_logical(row['logical']))
                pinned = self.rows.get(key)
                if not pinned or (row['md5'], row['size']) != (pinned['expected_md5'], pinned['expected_size']):
                    raise ValueError('recovery does not match original manifest')
                if not re.fullmatch('[0-9a-f]{64}', row['sha256']):
                    raise ValueError('invalid recovery SHA-256')
                # Never follow an arbitrary path supplied by a recovery JSON.
                path = root / 'objects' / row['sha256'][:2] / row['sha256']
                self.recovered[key] = (path, row['sha256'])

    def get(self, manifest, logical):
        key = (manifest, safe_logical(logical))
        row = self.rows.get(key)
        if not row:
            raise KeyError('not in original manifest')
        if row['status'] == 'verified':
            with zipfile.ZipFile(self.apk) as archive:
                raw = archive.read(row['source'])
            expected_sha = row['source_sha256']
        elif key in self.recovered:
            path, expected_sha = self.recovered[key]
            raw = path.read_bytes()
        else:
            raise KeyError('original payload is not recovered')
        digest = hashlib.sha256(raw).hexdigest()
        if (len(raw) != row['expected_size'] or hashlib.md5(raw).hexdigest() != row['expected_md5']
            or digest != expected_sha):
            raise ValueError('resource verification failed')
        return raw, digest

    def status(self):
        counts = {}
        for name in ('project.manifest', 'project_preload.manifest'):
            rows = [r for k, r in self.rows.items() if k[0] == name]
            bundled = sum(r['status'] == 'verified' for r in rows)
            recovered = sum(k[0] == name and self.rows[k]['status'] != 'verified' for k in self.recovered)
            counts[name] = dict(records=len(rows), bundled=bundled, recovered=recovered,
                                unresolved=len(rows) - bundled - recovered)
        return dict(scope='local-original-resource-recovery-transport', apk_sha256=APK_SHA256,
                    native_startup_integrated=False, manifests=counts)


def make_handler(resources):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def send(self, status, raw, headers=None, head=False):
            self.send_response(status)
            self.send_header('Content-Length', str(len(raw)))
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Content-Type-Options', 'nosniff')
            for key, value in (headers or {}).items():
                self.send_header(key, value)
            self.end_headers()
            if not head:
                try:
                    self.wfile.write(raw)
                except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                    pass  # Transfer cancellation is not a successful receipt.

        def do_HEAD(self):
            self.do_GET(head=True)

        def do_GET(self, head=False):
            parsed = urlsplit(self.path)
            try:
                if parsed.path == '/status':
                    return self.send(200, json.dumps(resources.status()).encode(),
                                     {'Content-Type': 'application/json'}, head)
                if parsed.path != '/resource':
                    raise KeyError('unknown resource route')
                query = parse_qs(parsed.query, strict_parsing=True, max_num_fields=2)
                if set(query) != {'manifest', 'path'} or any(len(v) != 1 for v in query.values()):
                    raise ValueError('invalid resource request')
                raw, sha = resources.get(query['manifest'][0], query['path'][0])
                headers = {'Content-Type': 'application/octet-stream', 'ETag': '"' + sha + '"',
                           'X-Resource-SHA256': sha, 'Accept-Ranges': 'bytes'}
                range_value = self.headers.get('Range')
                if range_value:
                    match = re.fullmatch(r'bytes=(\d+)-(\d*)', range_value)
                    size = len(raw)
                    if not match:
                        return self.send(416, b'', {'Content-Range': f'bytes */{size}'}, head)
                    start = int(match[1])
                    end = min(int(match[2]), size - 1) if match[2] else size - 1
                    if start >= size or end < start:
                        return self.send(416, b'', {'Content-Range': f'bytes */{size}'}, head)
                    headers['Content-Range'] = f'bytes {start}-{end}/{size}'
                    return self.send(206, raw[start:end + 1], headers, head)
                return self.send(200, raw, headers, head)
            except (KeyError, FileNotFoundError):
                self.send(404, b'Original resource unavailable', head=head)
            except (ValueError, OSError, zipfile.BadZipFile):
                self.send(422, b'Resource request or verification failed', head=head)
    return Handler


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--stores', type=Path, nargs='+', required=True)
    parser.add_argument('--port', type=int, default=8899)
    args = parser.parse_args()
    resources = OriginalResources(args.apk, args.stores)
    server = ThreadingHTTPServer(('127.0.0.1', args.port), make_handler(resources))
    print(json.dumps(dict(address=server.server_address, **resources.status())), flush=True)
    try:
        server.serve_forever()
    finally:
        server.server_close()


if __name__ == '__main__':
    main()
