"""Regression: a wire-slot extension must not disable legacy ownership bridges."""
import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from build_multiplayer_identity_probe import adapt_verified_module_size

PROFILE={'patchedSha256':'482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58','recordRva':40330480}

class Compatibility(unittest.TestCase):
 def test_exact_size_guards_change_without_touching_offsets_or_pins(self):
  declarations=[b'const SIZE=40330480;',b'const EXPECTED_MODULE_SIZE=40330480;',b'const __p448614_size=40330480;']+[b'const SIZE = 40330480;']*10
  source=b'\n'.join(declarations)+b'\n{"recordRva":40330480};const PIN=[[0xba2194,0xa9bd57f6]];'
  candidate=adapt_verified_module_size(source,PROFILE)
  self.assertEqual(candidate.count(b'40330504'),13)
  self.assertIn(b'{"recordRva":40330480};const PIN=[[0xba2194,0xa9bd57f6]];',candidate)
  self.assertNotIn(b'>=40330504',candidate)
 def test_unknown_library_or_slot_rejected(self):
  for profile in [{**PROFILE,'patchedSha256':'0'*64},{**PROFILE,'recordRva':0}]:
   with self.assertRaises(ValueError):adapt_verified_module_size(b'const SIZE=40330480;'*13,profile)
 def test_incomplete_or_changed_boot_rejected(self):
  for count in [0,12,14]:
   with self.assertRaises(ValueError):adapt_verified_module_size(b'const SIZE=40330480;'*count,PROFILE)

if __name__=='__main__':unittest.main()
