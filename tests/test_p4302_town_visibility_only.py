import unittest
from pathlib import Path
import tools.build_p4302_town_visibility_arm64 as m

ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/"client"/"p4302_town_visibility_only.js"

class P4302VisibilityOnlyTests(unittest.TestCase):
    def test_visibility_only_scope(self):
        text=SRC.read_text(encoding="utf-8")
        for marker in ("0xfd389c","0xfd5120","0xfd547c","0x17aeab0",
                       "town-shop-visible","town-announce-hidden","town-mission-visible",
                       "SAOMDP4301TownRestore.dispose"):
            self.assertIn(marker,text)
        for forbidden in ("releaseGate","bannerInitWidget","bannerMasterLookup",
                          "flatStringCopy","cachedPreview","refreshPreview",
                          "JNI_GetCreatedJavaVMs","/v1/gacha/draw",
                          "Interceptor.replace","Memory.patchCode"):
            self.assertNotIn(forbidden,text)
        m.read_js(SRC)

if __name__=="__main__":
    unittest.main()
