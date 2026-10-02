import unittest
from tools.p436_story_master_contract import build_contract

class P436StoryMasterContractTests(unittest.TestCase):
    def test_exact_build555_main_story_chain(self):
        c=build_contract()
        self.assertEqual(c["scope"],"p436-build555-main-story-master-contract")
        self.assertEqual(c["build"],555)
        self.assertEqual(c["worldIds"],[1001,1002,1003])
        self.assertEqual(c["questCount"],249)
        self.assertEqual(c["appearanceRowCount"],498)
        self.assertEqual(c["battleQuestCount"],137)
        self.assertEqual(c["storyNodeCount"],112)
        self.assertEqual(c["rootQuestId"],1001001)
        self.assertEqual(c["missionUnlockQuestId"],1002001)
        self.assertEqual(c["finalQuestId"],1044004)
        self.assertEqual(c["finalTag"],"Story 14-4")
        self.assertTrue(c["linearChain"])
        self.assertEqual(c["branchingPredecessors"],0)
        self.assertEqual(c["missingPredecessors"],0)
        self.assertEqual(c["allBattleDifficulties"],[1,2])

    def test_early_original_progression_is_exact(self):
        c=build_contract()
        early=c["earlyChain"]
        self.assertEqual(early[0],{
          "questId":1001001,"tag":"Quest 1-1","type":"Quest",
          "firstStageId":10010011,"requiredClearedQuest":0
        })
        self.assertEqual(early[1],{
          "questId":1002001,"tag":"Quest 2-1","type":"Quest",
          "firstStageId":10020011,"requiredClearedQuest":1001001
        })
        self.assertEqual(early[2],{
          "questId":1002002,"tag":"Story 2-2","type":"Story",
          "firstStageId":10020021,"requiredClearedQuest":1002001
        })
        self.assertEqual(early[3],{
          "questId":1002003,"tag":"Quest 2-3","type":"Quest",
          "firstStageId":10020031,"requiredClearedQuest":1002002
        })

if __name__=="__main__":
    unittest.main()
