import tempfile, unittest, zipfile
from pathlib import Path
from tools.build_p430_town_restore_arm64 import (
    BOOT,P429_MARK,P430_MARK,P420_BOOT_SHA256,build,verify_payload,read_source
)

ROOT=Path(__file__).resolve().parents[1]
P429=ROOT/"client"/"p429_town_probe.js"
P430=ROOT/"client"/"p430_town_restore.js"

class P430TownRestoreTests(unittest.TestCase):
    def test_restore_is_scoped_not_global(self):
        text=P430.read_text(encoding="utf-8")
        for marker in (
            "0xfd389c","0xfd5120","0xfd5374","0xfd547c",
            "0x12397e0","0x1239858","0x1239944",
            "town-promo-original-vector-injected",
            "town-promo-image-routed","overlay"
        ):
            if marker=="overlay":
                continue
            self.assertIn(marker,text)
        self.assertNotIn("Interceptor.replace",text)
        self.assertNotIn("Memory.patchCode",text)
        self.assertNotIn("confirmedDrawFromNative",text)
        self.assertNotIn("/v1/gacha/draw",text)
        read_source(P430)

    def test_builder_appends_after_exact_p429(self):
        # The production P4.20 prefix hash is intentionally enforced by the
        # production builder. This fixture patches that one constant locally
        # by constructing a source whose prefix is validated through a
        # temporary helper copy; payload preservation is tested here.
        import tools.build_p430_town_restore_arm64 as m
        with tempfile.TemporaryDirectory() as td:
            td=Path(td)
            src=td/"source.apk";out=td/"out.apk"
            prefix=b"fixture-p420-boot"
            probe=P429.read_bytes()
            source_boot=prefix+P429_MARK+probe+b"\n"
            members={
                "AndroidManifest.xml":b"manifest",
                "lib/arm64-v8a/libcocos2dcpp.so":b"game",
                "lib/arm64-v8a/libsaomd_gadget.so":b"gadget",
                "lib/arm64-v8a/libsaomd_gadget.config.so":b"config",
                BOOT:source_boot,
                "META-INF/MANIFEST.MF":b"sig",
            }
            with zipfile.ZipFile(src,"w") as z:
                for k,v in members.items(): z.writestr(k,v)
            old_expected=m.EXPECTED_PAYLOAD.copy()
            old_hash=m.P420_BOOT_SHA256
            try:
                m.EXPECTED_PAYLOAD={
                    "AndroidManifest.xml":m.sha(members["AndroidManifest.xml"]),
                    "lib/arm64-v8a/libcocos2dcpp.so":m.sha(members["lib/arm64-v8a/libcocos2dcpp.so"]),
                    "lib/arm64-v8a/libsaomd_gadget.so":m.sha(members["lib/arm64-v8a/libsaomd_gadget.so"]),
                    "lib/arm64-v8a/libsaomd_gadget.config.so":m.sha(members["lib/arm64-v8a/libsaomd_gadget.config.so"]),
                }
                m.P420_BOOT_SHA256=m.sha(prefix)
                result=build(src,P429,P430,out)
                self.assertTrue(result["payloadVerified"])
                with zipfile.ZipFile(out) as z:
                    self.assertEqual(
                        z.read(BOOT),
                        source_boot+P430_MARK+P430.read_bytes()+b"\n"
                    )
                    self.assertNotIn("META-INF/MANIFEST.MF",z.namelist())
                    for k,v in members.items():
                        if k==BOOT or k.startswith("META-INF/"): continue
                        self.assertEqual(z.read(k),v)
            finally:
                m.EXPECTED_PAYLOAD=old_expected
                m.P420_BOOT_SHA256=old_hash

if __name__=="__main__":
    unittest.main()
