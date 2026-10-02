import unittest
from pathlib import Path
import tools.build_p434_quest_autoprobe_arm64 as m

class P434AutonomousProbeTests(unittest.TestCase):
    def test_installed_lineage_is_script_mode(self):
        self.assertEqual(
            m.CONFIG_BYTES,
            b'{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}'
        )
        self.assertEqual(m.CONFIG_SHA,"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005")
        self.assertEqual(m.P433_LIB_SHA,"2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")
        self.assertEqual(m.P420_BOOT_SHA,"f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69")

    def test_probe_is_autonomous_logcat_only(self):
        src=(Path(__file__).resolve().parents[1]/"client"/"p434_quest_progress_autoprobe.js").read_text(encoding="utf-8")
        self.assertIn("SAOMD_P434",src)
        self.assertIn("__android_log_write",src)
        self.assertIn("hostFridaRequired:false",src)
        self.assertIn("quest-detail",src)
        self.assertIn("quest-result-fetch",src)
        self.assertIn("cleared-quests-fetch",src)
        self.assertIn("release-gate-return",src)
        self.assertNotIn("Interceptor.replace",src)
        self.assertNotIn("send({",src)
        self.assertNotIn("rpc.exports",src)

    def test_probe_pins_p433_mission_state(self):
        src=(Path(__file__).resolve().parents[1]/"client"/"p434_quest_progress_autoprobe.js").read_text(encoding="utf-8")
        for token in ("f5030032","1f2003d5","e1031f2a","d8d9ee97","9dd9ee97"):
            self.assertIn(token,src)

    def test_builder_only_replaces_boot_member(self):
        src=Path(m.__file__).read_text(encoding="utf-8")
        self.assertIn("payload=patched if info.filename==BOOT else zin.read(info)",src)
        self.assertIn('"changedPayloadMembers":[BOOT]',src)
        self.assertIn('"libcocosChanged":False',src)
        self.assertIn('"gadgetConfigMode":"script"',src)

if __name__=="__main__":
    unittest.main()
