import hashlib,io,unittest,zipfile
from tools.audit_original_content import safe_path,validate_manifest,verify_entry

class OriginalContentTests(unittest.TestCase):
 def test_asset_path_cannot_escape_release(self):
  for path in ('../a','a/../b','/a','a\\b','a//b','C:/a','./a'):
   with self.subTest(path=path),self.assertRaises(ValueError):safe_path(path)
  self.assertEqual(safe_path('ui/town/town.png'),'ui/town/town.png')
 def test_exact_bytes_required_even_when_name_and_size_match(self):
  blob=io.BytesIO()
  with zipfile.ZipFile(blob,'w') as z:z.writestr('asset',b'good')
  with zipfile.ZipFile(blob) as z:
   entry=z.getinfo('asset')
   self.assertIsNone(verify_entry(z,entry,{'size':4,'md5':hashlib.md5(b'evil').hexdigest()}))
   self.assertIsNone(verify_entry(z,entry,{'size':5,'md5':hashlib.md5(b'good').hexdigest()}))
   self.assertEqual(verify_entry(z,entry,{'size':4,'md5':hashlib.md5(b'good').hexdigest()}),hashlib.sha256(b'good').hexdigest())
 def test_invalid_or_unbounded_manifest_rejected(self):
  for size in (True,-1,0,256*1024*1024+1):
   with self.subTest(size=size),self.assertRaises(ValueError):
    validate_manifest({'assets':{'a':{'size':size,'md5':'0'*32}}})

if __name__=='__main__':unittest.main()
