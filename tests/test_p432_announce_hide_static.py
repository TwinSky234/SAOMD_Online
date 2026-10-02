import hashlib
import unittest
from pathlib import Path
import tools.build_p432_announce_hide_static as m

class P432AnnounceHideTests(unittest.TestCase):
    def test_exact_instruction_and_context(self):
        self.assertEqual(m.ANNOUNCE_OFFSET,0xFD5110)
        self.assertEqual(m.ANNOUNCE_OLD.hex(),"e1030032")
        self.assertEqual(m.ANNOUNCE_NEW.hex(),"e1031f2a")
        self.assertEqual(m.ANNOUNCE_CONTEXT_BEFORE.hex(),"480340f908b140f9")
        self.assertEqual(m.ANNOUNCE_CONTEXT_AFTER.hex(),"f8030032e0031aaa00013fd6")
        self.assertEqual(m.MISSION_P431.hex(),"1f2003d5")

    def test_exact_single_instruction_patch(self):
        size=m.MISSION_OFFSET+8
        original=bytearray(size)
        original[m.ANNOUNCE_OFFSET-len(m.ANNOUNCE_CONTEXT_BEFORE):m.ANNOUNCE_OFFSET]=m.ANNOUNCE_CONTEXT_BEFORE
        original[m.ANNOUNCE_OFFSET:m.ANNOUNCE_OFFSET+4]=m.ANNOUNCE_OLD
        original[m.ANNOUNCE_OFFSET+4:m.ANNOUNCE_OFFSET+4+len(m.ANNOUNCE_CONTEXT_AFTER)]=m.ANNOUNCE_CONTEXT_AFTER
        original[m.MISSION_OFFSET:m.MISSION_OFFSET+4]=m.MISSION_P431
        patched=m.patch_lib(bytes(original))
        self.assertEqual(patched[m.ANNOUNCE_OFFSET:m.ANNOUNCE_OFFSET+4],m.ANNOUNCE_NEW)
        self.assertEqual(patched[m.MISSION_OFFSET:m.MISSION_OFFSET+4],m.MISSION_P431)
        diffs=[i for i,(a,b) in enumerate(zip(original,patched)) if a!=b]
        self.assertEqual(diffs,[m.ANNOUNCE_OFFSET+2,m.ANNOUNCE_OFFSET+3])
        self.assertEqual(patched[:m.ANNOUNCE_OFFSET],bytes(original[:m.ANNOUNCE_OFFSET]))
        self.assertEqual(patched[m.ANNOUNCE_OFFSET+4:],bytes(original[m.ANNOUNCE_OFFSET+4:]))

    def test_scope_is_announce_only(self):
        src=(Path(__file__).resolve().parents[1]/"tools"/"build_p432_announce_hide_static.py").read_text(encoding="utf-8")
        self.assertIn('"announceHidden":True',src)
        self.assertIn('"missionVisibilityPreserved":True',src)
        self.assertIn('"missionClickRoutingChanged":False',src)
        self.assertIn('"shopChanged":False',src)
        self.assertIn('"townPromoChanged":False',src)
        self.assertIn('"scoutChanged":False',src)

if __name__=="__main__":
    unittest.main()
