import unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
SRC=(ROOT/"android"/"java"/"org"/"cocos2dx"/"lib"/"SaomdStandaloneScoutGateway.java").read_text(encoding="utf-8")

class P436StoryGatewaySourceTests(unittest.TestCase):
    def test_story_clear_is_durably_journaled_before_worker(self):
        journal=SRC.index("atomicWriteJson(storyPending(application),pending);")
        cas=SRC.index("STORY_SYNC_IN_PROGRESS.compareAndSet(false,true)",journal)
        thread=SRC.index('new Thread(new StoryNetworkTask(application,"clear"',cas)
        self.assertLess(journal,cas)
        self.assertLess(cas,thread)

    def test_boot_sync_chains_pending_clear_before_waking_waiters(self):
        begin=SRC.index("if(retryPending) retryPendingStoryClearFromNative();")
        notify=SRC.index("STORY_CACHE_MONITOR.notifyAll();",begin)
        self.assertLess(begin,notify)

    def test_await_does_not_return_stale_cache_while_clear_is_pending(self):
        start=SRC.index("public static String awaitStoryProgressFromNative")
        end=SRC.index("public static long storyCacheAgeMsFromNative",start)
        body=SRC[start:end]
        self.assertIn("JSONObject pending=readStoryPending(application);",body)
        self.assertIn("value!=null && pending==null",body)
        self.assertIn("retryPendingStoryClearFromNative()",body)
        self.assertIn("while(true)",body)
        self.assertIn("pending==null && !STORY_SYNC_IN_PROGRESS.get()",body)

    def test_story_network_uses_existing_private_installation_credential(self):
        start=SRC.index("private static JSONObject storyApi")
        end=SRC.index("private static void persistStoryCache",start)
        body=SRC[start:end]
        self.assertIn('"Bearer "+existingCredential(application)',body)
        self.assertNotIn("SUPABASE_ANON",body)
        self.assertNotIn("service_role",body)

    def test_story_world_scope_and_mission_id_are_pinned(self):
        self.assertIn('missionUnlockQuestId")!=1002001L',SRC)
        self.assertIn("worlds.getInt(0)!=1001",SRC)
        self.assertIn("worlds.getInt(1)!=1002",SRC)
        self.assertIn("worlds.getInt(2)!=1003",SRC)

if __name__=="__main__":
    unittest.main()
