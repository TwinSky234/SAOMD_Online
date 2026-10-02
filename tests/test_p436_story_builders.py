import hashlib, unittest
from pathlib import Path
import tools.build_p436_story_base as base
import tools.build_p436_story_bridge_arm64 as arm
from tools.r5_m8_gateway_dex_contract import inspect_gateway_dex

ROOT=Path(__file__).resolve().parents[1]

class P436StoryBuildersTests(unittest.TestCase):
    def test_generated_gateway_dex_is_exact_reviewed_p436(self):
        dex=ROOT/"generated"/"p436"/"classes2.dex"
        data=dex.read_bytes()
        self.assertEqual(hashlib.sha256(data).hexdigest(),base.NEW_DEX_SHA256)
        meta=inspect_gateway_dex(data)
        methods=set(meta["methodNames"])
        for name in (
            "startStoryProgressSyncFromNative","cachedStoryProgressFromNative",
            "awaitStoryProgressFromNative","submitStoryBattleClearFromNative",
            "submitStoryReadClearFromNative"
        ):
            self.assertIn(name,methods)
        self.assertEqual(meta["storyMethodSignatures"],{
            "startStoryProgressSyncFromNative":"()Z",
            "cachedStoryProgressFromNative":"()Ljava/lang/String;",
            "submitStoryClearFromNative":"(JJLjava/lang/String;)Z",
            "submitStoryBattleClearFromNative":"(JJ)Z",
            "submitStoryReadClearFromNative":"(J)Z",
            "retryPendingStoryClearFromNative":"()Z",
            "storyCacheAgeMsFromNative":"()J",
            "awaitStoryProgressFromNative":"(I)Ljava/lang/String;",
        })

    def test_base_builder_changes_only_classes2(self):
        src=Path(base.__file__).read_text(encoding="utf-8")
        self.assertEqual(base.SOURCE_BASE_SHA256,
          "a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3")
        self.assertIn("if changed!=[DEX_NAME]",src)
        self.assertIn('"changedPayloadMembers":[DEX_NAME]',src)

    def test_arm_builder_strips_stable_p4341_only(self):
        src=Path(arm.__file__).read_text(encoding="utf-8")
        self.assertEqual(arm.P433_LIB_SHA,
          "2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")
        self.assertIn("boot.count(OLD_BEGIN)!=1",src)
        self.assertIn("if sha(base)!=P420_BOOT_SHA",src)
        self.assertIn("strip_old(source_boot)+NEW_BEGIN+new_bytes()+NEW_END",src)
        self.assertIn('"changedPayloadMembers":[BOOT]',src)

    def test_final_scripts_exist(self):
        for name in (
          "Prepare-SAOMD-P4.36-Registered-Story.ps1",
          "Install-SAOMD-P4.36-Registered-Story.ps1",
          "Collect-SAOMD-P4.36-Registered-Story.ps1"
        ):
            self.assertTrue((ROOT/"tools"/"m8"/name).is_file())

if __name__=="__main__":
    unittest.main()
