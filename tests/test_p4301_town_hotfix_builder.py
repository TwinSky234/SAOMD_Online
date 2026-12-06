import tempfile, unittest, zipfile
from pathlib import Path
import tools.build_p4301_town_hotfix_arm64 as m

ROOT=Path(__file__).resolve().parents[1]
P429=ROOT/"client"/"p429_town_probe.js"
P430=ROOT/"client"/"p430_town_restore.js"
P4301=ROOT/"client"/"p4301_town_restore_hotfix.js"

class P4301HotfixTests(unittest.TestCase):
    def test_hotfix_retires_probe_and_drops_shared_entry_pin(self):
        text=P4301.read_text(encoding="utf-8")
        self.assertIn("SAOMDP429TownProbe.dispose",text)
        self.assertIn("SAOMDP4301TownRestore",text)
        self.assertNotIn("[0xdeffb4,0xa9be4ff4]",text)
        self.assertNotIn("Interceptor.replace",text)
        self.assertNotIn("Memory.patchCode",text)
        m.read_js(P4301)

    def test_builder_appends_only_hotfix(self):
        with tempfile.TemporaryDirectory() as td:
            td=Path(td)
            src=td/"src.apk";out=td/"out.apk"
            prefix=b"fixture-p420"
            boot=(prefix+m.P429_MARK+P429.read_bytes()+b"\n"+
                  m.P430_MARK+P430.read_bytes()+b"\n")
            members={
              "AndroidManifest.xml":b"manifest",
              "lib/arm64-v8a/libcocos2dcpp.so":b"game",
              "lib/arm64-v8a/libsaomd_gadget.so":b"gadget",
              "lib/arm64-v8a/libsaomd_gadget.config.so":b"config",
              m.BOOT:boot,
              "META-INF/MANIFEST.MF":b"sig",
            }
            with zipfile.ZipFile(src,"w") as z:
                for k,v in members.items(): z.writestr(k,v)
            old_immutable=m.IMMUTABLE.copy();old_p420=m.P420_SHA
            try:
                m.IMMUTABLE={k:m.sha(v) for k,v in members.items()
                             if k in old_immutable}
                m.P420_SHA=m.sha(prefix)
                result=m.build(src,P429,P430,P4301,out)
                self.assertTrue(result["payloadVerified"])
                with zipfile.ZipFile(out) as z:
                    self.assertEqual(z.read(m.BOOT),
                        boot+m.P4301_MARK+P4301.read_bytes()+b"\n")
                    for k,v in members.items():
                        if k==m.BOOT or k.startswith("META-INF/"): continue
                        self.assertEqual(z.read(k),v)
            finally:
                m.IMMUTABLE=old_immutable
                m.P420_SHA=old_p420

if __name__=="__main__":
    unittest.main()
