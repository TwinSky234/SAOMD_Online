import tempfile, unittest, zipfile
from pathlib import Path
from tools.build_p429_town_probe_arm64 import (
    BOOT, build, verify_unsigned, expected_boot, read_probe
)

ROOT=Path(__file__).resolve().parents[1]
PROBE=ROOT/"client"/"p429_town_probe.js"

class P429TownProbeTests(unittest.TestCase):
    def test_probe_is_observe_only_and_pinned(self):
        text=PROBE.read_text(encoding="utf-8")
        for marker in (
            "gate:0xdeffb4","shopReturn:0x12397e0",
            "missionVisibilityReturn:0x1239858",
            "missionFollowupReturn:0x1239944",
            "bannerWidgetInit:0xfd355c",
            "town-probe-armed","readOnly:true",
        ):
            self.assertIn(marker,text)
        for forbidden in (
            "retval.replace","Interceptor.replace","Memory.patchCode",
            "this.context",".writePointer(", ".writeU32(", ".writeS32(",
            "confirmedDrawFromNative","/v1/gacha/draw",
        ):
            self.assertNotIn(forbidden,text)
        read_probe(PROBE)

    def test_builder_replaces_only_boot_payload(self):
        with tempfile.TemporaryDirectory() as td:
            td=Path(td)
            src=td/"source.apk"; out=td/"candidate.apk"
            members={
                "AndroidManifest.xml":b"manifest",
                "lib/arm64-v8a/libcocos2dcpp.so":b"game",
                "lib/arm64-v8a/libsaomd_gadget.so":b"gadget",
                "lib/arm64-v8a/libsaomd_gadget.config.so":b"config",
                BOOT:b"existing-p420-agent",
                "META-INF/MANIFEST.MF":b"old-signature",
                "META-INF/ANDROIDD.SF":b"old-signature",
                "META-INF/ANDROIDD.RSA":b"old-signature",
            }
            with zipfile.ZipFile(src,"w") as z:
                for name,data in members.items(): z.writestr(name,data)
            report=build(src,PROBE,out,test_fixture=True)
            self.assertTrue(report["readOnlyProbe"])
            verify_unsigned(src,PROBE,out,test_fixture=True)
            with zipfile.ZipFile(out) as z:
                names=set(z.namelist())
                self.assertNotIn("META-INF/MANIFEST.MF",names)
                self.assertNotIn("META-INF/ANDROIDD.SF",names)
                self.assertNotIn("META-INF/ANDROIDD.RSA",names)
                self.assertEqual(
                    z.read(BOOT),
                    expected_boot(members[BOOT],PROBE.read_bytes())
                )
                for name,data in members.items():
                    if name.startswith("META-INF/") or name==BOOT: continue
                    self.assertEqual(z.read(name),data)

if __name__=="__main__":
    unittest.main()
