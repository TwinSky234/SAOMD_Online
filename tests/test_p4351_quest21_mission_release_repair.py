import unittest
from pathlib import Path
import tools.build_p4351_quest21_mission_release_repair as m

ROOT=Path(__file__).resolve().parents[1]

class P4351RepairTests(unittest.TestCase):
    def test_old_agent_contains_exact_rejected_guard(self):
        data=(ROOT/"client"/"p435_quest21_mission_release.js").read_bytes()
        self.assertIn(m.BAD_GUARD,data)
        self.assertNotIn(m.GOOD_GUARD,data)

    def test_new_agent_contains_exact_build555_guard(self):
        data=(ROOT/"client"/"p4351_quest21_mission_release.js").read_bytes()
        self.assertIn(m.GOOD_GUARD,data)
        self.assertNotIn(m.BAD_GUARD,data)
        self.assertIn(b"SAOMD_P4351",data)

    def test_repair_keeps_exact_lineage(self):
        self.assertEqual(m.P433_LIB_SHA,"2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")
        self.assertEqual(m.P420_BOOT_SHA,"f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69")
        self.assertEqual(m.CONFIG_SHA,"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005")

    def test_builder_strips_rejected_p435_then_adds_p4351(self):
        src=Path(m.__file__).read_text(encoding="utf-8")
        self.assertIn("embedded!=old_agent_bytes()",src)
        self.assertIn("if sha(base)!=P420_BOOT_SHA:",src)
        self.assertIn("strip_p435(source_boot)+NEW_BEGIN+new_agent_bytes()+NEW_END",src)
        self.assertIn('"changedPayloadMembers":[BOOT]',src)

    def test_powershell_files_exist(self):
        for name in (
            "Prepare-SAOMD-P4.35.1-Quest21-Mission-Release.ps1",
            "Install-SAOMD-P4.35.1-Quest21-Mission-Release.ps1",
            "Collect-SAOMD-P4.35.1-Quest21-Mission-Release.ps1",
        ):
            self.assertTrue((ROOT/"tools"/"m8"/name).is_file())

if __name__=="__main__":
    unittest.main()
