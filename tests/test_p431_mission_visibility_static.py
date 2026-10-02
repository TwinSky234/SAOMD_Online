import hashlib, unittest
from pathlib import Path
import tools.build_p431_mission_visibility_static as m

class P431MissionStaticTests(unittest.TestCase):
    def test_exact_original_context_bytes(self):
        self.assertEqual(m.CONTEXT_BEFORE.hex(),"a80240f908b140f909000012")
        self.assertEqual(m.OLD.hex(),"89070036")
        self.assertEqual(m.CONTEXT_AFTER.hex(),"e10300323b000014")
    def test_exact_single_instruction_patch(self):
        original=bytearray(m.OFFSET+32)
        original[m.OFFSET-len(m.CONTEXT_BEFORE):m.OFFSET]=m.CONTEXT_BEFORE
        original[m.OFFSET:m.OFFSET+4]=m.OLD
        original[m.OFFSET+4:m.OFFSET+4+len(m.CONTEXT_AFTER)]=m.CONTEXT_AFTER
        expected=bytearray(original)
        expected[m.OFFSET:m.OFFSET+4]=m.NEW
        old_hash=m.PATCHED_LIB_SHA
        try:
            m.PATCHED_LIB_SHA=hashlib.sha256(expected).hexdigest()
            patched=m.patch_lib(bytes(original))
        finally:
            m.PATCHED_LIB_SHA=old_hash
        self.assertEqual(patched[m.OFFSET:m.OFFSET+4],m.NEW)
        diffs=[i for i,(a,b) in enumerate(zip(original,patched)) if a!=b]
        self.assertEqual(diffs,list(range(m.OFFSET,m.OFFSET+4)))

    def test_patch_is_mission_visibility_only(self):
        src=(Path(__file__).resolve().parents[1]/"tools"/"build_p431_mission_visibility_static.py").read_text(encoding="utf-8")
        self.assertIn("0xFD5380",src)
        self.assertIn('missionVisibilityOnly":True',src)
        self.assertIn('missionClickRoutingChanged":False',src)
        self.assertIn('shopChanged":False',src)
        self.assertIn('announceChanged":False',src)
        self.assertIn('townPromoChanged":False',src)

if __name__=="__main__":
    unittest.main()
