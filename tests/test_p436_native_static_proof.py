import json,re,unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]

class P436NativeStaticProofTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.proof=json.loads((ROOT/"docs"/"P4_36_NATIVE_STATIC_PROOF.json").read_text(encoding="utf-8"))
        cls.bridge=(ROOT/"client"/"p436_registered_story_bridge.js").read_text(encoding="utf-8")

    def test_original_build555_source_is_pinned(self):
        self.assertEqual(self.proof["build"],555)
        self.assertEqual(
            self.proof["source"]["libcocos2dcppSha256"],
            "71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
        )

    def test_bridge_uses_proven_callback_entries(self):
        expected={
            0xe28630:self.proof["clearedQuestCallback"]["entry16"],
            0xdf3174:self.proof["saveStoryQuest"]["entry16"],
            0xdeffb4:self.proof["missionReleaseGate"]["entry16"],
        }
        guards={int(off,16):raw for off,raw in re.findall(
            r"\[0x([0-9a-f]+),'([0-9a-f]+)'\]",self.bridge)}
        for rva,raw in expected.items():
            self.assertEqual(guards.get(rva),raw,hex(rva))

    def test_story_quest_key_argument_is_statically_proven(self):
        story=self.proof["saveStoryQuest"]
        evidence={(x["rva"],x.get("nearLiteral")) for x in story["argumentEvidence"]}
        self.assertIn(("0xDF31F4","quest_key"),evidence)
        self.assertEqual(story["routeString"],"quest/save-story")
        self.assertIn("args[1].toUInt32()",self.bridge)

    def test_cleared_vector_layout_is_statically_proven(self):
        ev={x["rva"]:x["instruction"] for x in self.proof["clearedQuestCallback"]["evidence"]}
        self.assertEqual(ev["0xE2865C"],"ldr x8, [x1]")
        self.assertEqual(ev["0xE28660"],"ldrb w24, [x2]")
        self.assertEqual(ev["0xE28668"],"ldp x21, x22, [x8]")
        self.assertIn("rewriteClearedVector(args[1],args[2])",self.bridge)
        self.assertIn("const vector=argVector.readPointer();",self.bridge)
        self.assertIn("argSuccess.writeU8(1)",self.bridge)

if __name__=="__main__":
    unittest.main()


    def test_story_hook_requires_proven_completion_flag(self):
        callers=self.proof["saveStoryQuest"]["directCallerEvidence"]
        self.assertIn({"rva":"0xB597D4","instruction":"mov w4, #0x1"},callers)
        self.assertIn("const completionFlag=args[4].toUInt32()&1;",self.bridge)
        self.assertIn("if(completionFlag!==1)return;",self.bridge)
