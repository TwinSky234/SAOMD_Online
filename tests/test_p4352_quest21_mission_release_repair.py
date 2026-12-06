import re, unittest
from pathlib import Path
import tools.build_p4352_quest21_mission_release_repair as m

ROOT=Path(__file__).resolve().parents[1]

def guards(path):
    text=path.read_text(encoding="utf-8")
    return {int(off,16):value for off,value in re.findall(r"\[0x([0-9a-f]+),'([0-9a-f]+)'\]",text)}

class P4352RepairTests(unittest.TestCase):
    def test_all_overlapping_guards_match_proven_p4341(self):
        proven=guards(ROOT/"client"/"p4341_quest_save_context_autoprobe.js")
        current=guards(ROOT/"client"/"p4352_quest21_mission_release.js")
        common=set(proven)&set(current)
        self.assertTrue({0xd6bdc8,0xd636ec,0xd6dd50,0xdd4778,0xdd48a4,0xdeffb4,0xfc4fc0}.issubset(common))
        for off in common:
            self.assertEqual(current[off],proven[off],hex(off))

    def test_new_release_helpers_match_audited_build555_bytes(self):
        current=guards(ROOT/"client"/"p4352_quest21_mission_release.js")
        self.assertEqual(current[0xfc4e0c],"f85fbca9f65701a9f44f02a9fd7b03a9")
        self.assertEqual(current[0x180f85c],"f44fbea9fd7b01a9fd430091f37200b0")

    def test_fc4fc0_typo_is_removed(self):
        old=(ROOT/"client"/"p4351_quest21_mission_release.js").read_text(encoding="utf-8")
        new=(ROOT/"client"/"p4352_quest21_mission_release.js").read_text(encoding="utf-8")
        self.assertIn("f657bda9f44f01a9f44f02a9fd830091",old)
        self.assertIn("f657bda9f44f01a9fd7b02a9fd830091",new)
        self.assertNotIn("[0xfc4fc0,'f657bda9f44f01a9f44f02a9fd830091']",new)
        self.assertIn("fingerprint-audit-pass",new)

    def test_builder_replaces_exact_p4351_only(self):
        src=Path(m.__file__).read_text(encoding="utf-8")
        self.assertIn("embedded!=old_agent_bytes()",src)
        self.assertIn("if sha(base)!=P420_BOOT_SHA:",src)
        self.assertIn("strip_old(source_boot)+NEW_BEGIN+new_agent_bytes()+NEW_END",src)
        self.assertIn('"correctedFingerprintRva":"0xFC4FC0"',src)

    def test_powershell_files_exist(self):
        for name in (
            "Prepare-SAOMD-P4.35.2-Quest21-Mission-Release.ps1",
            "Install-SAOMD-P4.35.2-Quest21-Mission-Release.ps1",
            "Collect-SAOMD-P4.35.2-Quest21-Mission-Release.ps1",
        ):
            self.assertTrue((ROOT/"tools"/"m8"/name).is_file())

if __name__=="__main__":
    unittest.main()
