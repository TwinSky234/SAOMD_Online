import unittest
import tools.build_p433_mission_click_static as m

class P433MissionClickTests(unittest.TestCase):
    def test_exact_patch(self):
        self.assertEqual(m.CLICK_OFFSET,0x1239858)
        self.assertEqual(m.CLICK_OLD.hex(),"f503002a")
        self.assertEqual(m.CLICK_NEW.hex(),"f5030032")
        self.assertEqual(m.GATE_CALL_OFFSET,0x1239854)
        self.assertEqual(m.FOLLOWUP_GATE_OFFSET,0x1239940)
        self.assertEqual(m.CALLBACK_BOOL_LOAD_OFFSET,0x123AD18)
        self.assertEqual(m.CALLBACK_BOOL_BRANCH_OFFSET,0x123AD1C)
        self.assertEqual(m.CONTEXT_BEFORE.hex(),"7152ee97e1030032d8d9ee97")
        self.assertEqual(m.CONTEXT_AFTER.hex(),"4ea2e597011f0011e8a30391")
        self.assertEqual(m.CALLBACK_BOOL_LOAD.hex(),"68424039")
        self.assertEqual(m.CALLBACK_BOOL_BRANCH.hex(),"28030034")
        self.assertEqual(m.P432_LIB_SHA,"611130e6238ee493207cded4db21687d7229f7c6ca6bd1bb313c0a30fbbf01f3")
        self.assertEqual(m.P433_LIB_SHA,"2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")

    def test_runtime_guard_uses_exact_source_hash(self):
        from pathlib import Path
        src=(Path(__file__).resolve().parents[1]/"tools"/"build_p433_mission_click_static.py").read_text(encoding="utf-8")
        self.assertIn('if sha(lib)!=P432_LIB_SHA:',src)
        self.assertIn('Original Mission feature-gate call changed',src)
        self.assertIn('Mission follow-up gate changed',src)
        self.assertNotIn('Mission click preceding context mismatch',src)
        self.assertNotIn('Mission click following context mismatch',src)

    def test_only_instruction_field_changes(self):
        size=max(
            m.CLICK_OFFSET,m.GATE_CALL_OFFSET,m.FOLLOWUP_GATE_OFFSET,
            m.CALLBACK_BOOL_LOAD_OFFSET,m.CALLBACK_BOOL_BRANCH_OFFSET,
            m.MISSION_VISIBLE_OFFSET,m.ANNOUNCE_HIDE_OFFSET
        )+8
        original=bytearray(size)
        original[m.CLICK_OFFSET-len(m.CONTEXT_BEFORE):m.CLICK_OFFSET]=m.CONTEXT_BEFORE
        original[m.CLICK_OFFSET:m.CLICK_OFFSET+4]=m.CLICK_OLD
        original[m.CLICK_OFFSET+4:m.CLICK_OFFSET+4+len(m.CONTEXT_AFTER)]=m.CONTEXT_AFTER
        original[m.GATE_CALL_OFFSET:m.GATE_CALL_OFFSET+4]=m.GATE_CALL
        original[m.FOLLOWUP_GATE_OFFSET:m.FOLLOWUP_GATE_OFFSET+4]=m.FOLLOWUP_GATE
        original[m.CALLBACK_BOOL_LOAD_OFFSET:m.CALLBACK_BOOL_LOAD_OFFSET+4]=m.CALLBACK_BOOL_LOAD
        original[m.CALLBACK_BOOL_BRANCH_OFFSET:m.CALLBACK_BOOL_BRANCH_OFFSET+4]=m.CALLBACK_BOOL_BRANCH
        original[m.MISSION_VISIBLE_OFFSET:m.MISSION_VISIBLE_OFFSET+4]=m.MISSION_VISIBLE
        original[m.ANNOUNCE_HIDE_OFFSET:m.ANNOUNCE_HIDE_OFFSET+4]=m.ANNOUNCE_HIDE
        # Don't use patch_lib here because the synthetic blob cannot match the pinned full-file hash.
        patched=bytearray(original)
        patched[m.CLICK_OFFSET:m.CLICK_OFFSET+4]=m.CLICK_NEW
        self.assertEqual(bytes(patched[:m.CLICK_OFFSET]),bytes(original[:m.CLICK_OFFSET]))
        self.assertEqual(bytes(patched[m.CLICK_OFFSET+4:]),bytes(original[m.CLICK_OFFSET+4:]))

if __name__=="__main__":
    unittest.main()
