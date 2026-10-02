import unittest
from pathlib import Path
import tools.build_p4341_quest_save_context_arm64 as m

ROOT=Path(__file__).resolve().parents[1]

class P4341QuestSaveContextTests(unittest.TestCase):
    def test_exact_lineage_constants(self):
        self.assertEqual(m.P433_LIB_SHA,"2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")
        self.assertEqual(m.P420_BOOT_SHA,"f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69")
        self.assertEqual(m.CONFIG_SHA,"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005")
        self.assertEqual(m.CONFIG_BYTES,b'{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}')

    def test_new_probe_is_read_only_and_targets_save_context(self):
        src=(ROOT/"client"/"p4341_quest_save_context_autoprobe.js").read_text(encoding="utf-8")
        for token in (
            "SAOMD_P4341","0xd6bdc8","0xd636ec","0xd6dd50","0xdd4778","0xdd48a4",
            "quest-status-serialize-begin","quest-save-clear-state","quest-save-last-stage-id",
            "quest-save-dispatch","quest-result-fetch","release-presence-transition"
        ):
            self.assertIn(token,src)
        for token in ("Interceptor.replace","Memory.write","send({","rpc.exports"):
            self.assertNotIn(token,src)

    def test_builder_replaces_old_probe_not_base_boot(self):
        src=Path(m.__file__).read_text(encoding="utf-8")
        self.assertIn("if sha(base)!=P420_BOOT_SHA:",src)
        self.assertIn("embedded!=old_probe_bytes()",src)
        self.assertIn("base+NEW_BEGIN+new_probe_bytes()+NEW_END",src)
        self.assertIn("payload=patched if info.filename==BOOT else zin.read(info)",src)
        self.assertIn('"changedPayloadMembers":[BOOT]',src)
        self.assertIn('"libcocosChanged":False',src)

    def test_powershell_contracts_exist(self):
        for name in (
            "Prepare-SAOMD-P4.34.1-Quest-Save-Context.ps1",
            "Install-SAOMD-P4.34.1-Quest-Save-Context.ps1",
            "Collect-SAOMD-P4.34.1-Quest-Save-Context.ps1",
        ):
            self.assertTrue((ROOT/"tools"/"m8"/name).is_file())

if __name__=="__main__":
    unittest.main()
