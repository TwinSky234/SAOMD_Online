import unittest
from pathlib import Path
import tools.build_p435_quest21_mission_release as m

ROOT=Path(__file__).resolve().parents[1]

class P435Quest21MissionReleaseTests(unittest.TestCase):
    def test_exact_lineage_constants(self):
        self.assertEqual(m.P433_LIB_SHA,"2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")
        self.assertEqual(m.P420_BOOT_SHA,"f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69")
        self.assertEqual(m.CONFIG_SHA,"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005")

    def test_agent_accepts_only_quest21_stage_ids_and_proven_sequence(self):
        src=(ROOT/"client"/"p435_quest21_mission_release.js").read_text(encoding="utf-8")
        self.assertIn("new Set([100200101,100200102])",src)
        self.assertIn("value.saveDispatched&&",src)
        self.assertIn("value.postSaveClearState1&&",src)
        self.assertIn("age!==null&&age<=MAX_SUCCESS_WINDOW_MS",src)
        self.assertIn("releaseSetter(1,true)",src)
        self.assertIn("storedRelease1()",src)

    def test_offline_compatibility_is_release1_only(self):
        src=(ROOT/"client"/"p435_quest21_mission_release.js").read_text(encoding="utf-8")
        self.assertIn("if(this.releaseId!==1)return;",src)
        self.assertIn("result.replace(ptr(1))",src)
        self.assertIn("releaseId_1",src)

    def test_agent_does_not_touch_unrelated_subsystems(self):
        src=(ROOT/"client"/"p435_quest21_mission_release.js").read_text(encoding="utf-8")
        for token in ("walletModified:false","ownershipModified:false","scoutModified:false","questListModified:false"):
            self.assertIn(token,src)
        for token in ("fetch(","XMLHttpRequest","Authorization","Bearer "):
            self.assertNotIn(token,src)

    def test_builder_strips_p4341_before_adding_p435(self):
        src=Path(m.__file__).read_text(encoding="utf-8")
        self.assertIn("if embedded!=old_probe_bytes():",src)
        self.assertIn("if sha(base)!=P420_BOOT_SHA:",src)
        self.assertIn("base+NEW_BEGIN+new_agent_bytes()+NEW_END",src)
        self.assertIn('"changedPayloadMembers":[BOOT]',src)
        self.assertIn('"nativeLocalStorageMayWriteRelease1OnProvenClear":True',src)

    def test_powershell_contracts_exist(self):
        for name in (
            "Prepare-SAOMD-P4.35-Quest21-Mission-Release.ps1",
            "Install-SAOMD-P4.35-Quest21-Mission-Release.ps1",
            "Collect-SAOMD-P4.35-Quest21-Mission-Release.ps1",
        ):
            self.assertTrue((ROOT/"tools"/"m8"/name).is_file())

if __name__=="__main__":
    unittest.main()
