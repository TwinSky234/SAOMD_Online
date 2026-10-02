import unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
SQL=(ROOT/"supabase"/"migrations"/"20261003053500_story_progression_integrity.sql").read_text(encoding="utf-8")

class P436StoryMigrationTests(unittest.TestCase):
    def test_main_story_clear_trigger_fail_closes_scope_and_order(self):
        self.assertIn("validate_main_story_clear_row",SQL)
        self.assertIn("v_world NOT IN (1001,1002,1003)",SQL)
        self.assertIn("story clear prerequisite has not been cleared",SQL)
        self.assertIn("NEW.canonical_stage_id <> v_first_stage",SQL)
        self.assertIn("NEW.native_stage_id / 100 <> NEW.quest_id",SQL)
        self.assertIn("battle native difficulty is absent from original quest_level",SQL)

    def test_receipt_trigger_validates_original_type_and_difficulty(self):
        self.assertIn("validate_main_story_receipt_row",SQL)
        self.assertIn("story receipt kind disagrees with original quest type",SQL)
        self.assertIn("battle receipt difficulty is absent from original quest_level",SQL)

    def test_migration_does_not_delete_story_state(self):
        upper=SQL.upper()
        for token in ("TRUNCATE ","DELETE FROM ","DROP TABLE ","ALTER TABLE "):
            self.assertNotIn(token,upper)
        self.assertIn("CREATE TRIGGER story_quest_clears_integrity",SQL)
        self.assertIn("CREATE TRIGGER story_clear_receipts_integrity",SQL)

if __name__=="__main__":
    unittest.main()
