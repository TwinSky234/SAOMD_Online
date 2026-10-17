import hashlib
import tempfile
import unittest
from unittest.mock import patch
from pathlib import Path
from tools.saomd240_archive import validate_manifest, verify, APK_SIZE, APK_SHA256, PARTS
from tools import saomd240_archive as archive

def manifest():
    name = 'sword-art-online-memory-defrag-2-4-0.apk'
    return dict(format='saomd-original-apk-lossless-chunks-v1',original_name=name,
                original_size_bytes=APK_SIZE,original_sha256=APK_SHA256,chunk_size_bytes=209715200,
                parts=[dict(name=f'{name}.part{i:03}',size_bytes=s,sha256=h)
                       for i,(s,h) in enumerate(PARTS,1)])

class ArchiveTests(unittest.TestCase):
    def test_exclusive_reconstruction_and_failed_final_hash_never_publish(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);pieces=[b'ab',b'cd',b'ef',b'gh']
            profile=tuple((len(x),hashlib.sha256(x).hexdigest()) for x in pieces)
            digest=hashlib.sha256(b''.join(pieces)).hexdigest()
            for expected in [digest,'0'*64]:
                m=manifest();m['original_size_bytes']=8;m['original_sha256']=expected
                for row,data,(size,h) in zip(m['parts'],pieces,profile):
                    row.update(size_bytes=size,sha256=h);(root/row['name']).write_bytes(data)
                mp=root/'manifest.json';mp.write_text(__import__('json').dumps(m))
                dest=root/('good.apk' if expected==digest else 'bad.apk')
                with patch.multiple(archive,APK_SIZE=8,APK_SHA256=expected,PARTS=profile):
                    if expected==digest:
                        archive.reconstruct(mp,root,dest)
                        self.assertEqual(dest.read_bytes(),b'abcdefgh')
                        with self.assertRaises(FileExistsError):archive.reconstruct(mp,root,dest)
                        self.assertEqual(dest.read_bytes(),b'abcdefgh')
                    else:
                        with self.assertRaises(ValueError):archive.reconstruct(mp,root,dest)
                        self.assertFalse(dest.exists())
    def test_pinned_manifest(self):
        self.assertEqual(len(validate_manifest(manifest())),4)
    def test_reordered_missing_and_path_escape_parts_rejected(self):
        cases=[]
        m=manifest();m['parts'].reverse();cases.append(m)
        m=manifest();m['parts'].pop();cases.append(m)
        m=manifest();m['parts'][0]['name']='../original.apk';cases.append(m)
        m=manifest();m['parts'][0]['sha256']='0'*64;cases.append(m)
        m=manifest();m['original_sha256']='0'*64;cases.append(m)
        for m in cases:
            with self.subTest(m=m), self.assertRaises(ValueError):validate_manifest(m)
    def test_stream_digest_detects_same_size_corruption_and_truncation(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'part';p.write_bytes(b'original')
            h=hashlib.sha256(b'original').hexdigest();verify(p,8,h)
            p.write_bytes(b'changed!')
            with self.assertRaisesRegex(ValueError,'SHA-256'):verify(p,8,h)
            p.write_bytes(b'short')
            with self.assertRaisesRegex(ValueError,'size'):verify(p,8,h)

if __name__=='__main__':unittest.main()
