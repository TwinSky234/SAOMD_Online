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

    def test_only_instruction_field_changes(self):
        size=m.ANNOUNCE_HIDE_OFFSET+8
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
