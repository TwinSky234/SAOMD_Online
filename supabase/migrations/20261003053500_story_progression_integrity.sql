-- P4.36 database-level integrity guards for registered MAIN STORY progress.
-- Edge Function remains the normal writer; these triggers fail closed if a
-- future server bug attempts to persist an out-of-scope/out-of-order clear.

CREATE OR REPLACE FUNCTION saomd.validate_main_story_clear_row()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = saomd, public
AS $$
DECLARE
  v_world bigint;
  v_type text;
  v_kind text;
  v_first_stage bigint;
  v_required bigint;
  v_first_count integer;
  v_difficulty integer;
BEGIN
  SELECT q.world_id, q.payload->>'type'
    INTO v_world, v_type
  FROM saomd.quests q
  WHERE q.id = NEW.quest_id
    AND q.source_name = 'quest';

  IF v_world IS NULL OR v_world NOT IN (1001,1002,1003) THEN
    RAISE EXCEPTION 'story clear quest is outside registered main story';
  END IF;

  v_kind := CASE v_type WHEN 'Quest' THEN 'battle'
                        WHEN 'Story' THEN 'story'
                        ELSE NULL END;
  IF v_kind IS NULL OR NEW.clear_kind <> v_kind THEN
    RAISE EXCEPTION 'story clear kind disagrees with original quest type';
  END IF;

  SELECT count(*),
         min((m.payload->>'stage_id')::bigint),
         min((m.payload->>'required_cleared_quest')::bigint)
    INTO v_first_count, v_first_stage, v_required
  FROM saomd.master_records m
  WHERE m.source_name='quest_appearance'
    AND m.collection='items'
    AND (m.payload->>'quest_id')::bigint = NEW.quest_id
    AND (m.payload->>'required_cleared_quest')::bigint <> NEW.quest_id;

  IF v_first_count <> 1 OR v_first_stage IS NULL OR v_required IS NULL THEN
    RAISE EXCEPTION 'story clear original prerequisite row is ambiguous';
  END IF;

  IF NEW.canonical_stage_id <> v_first_stage THEN
    RAISE EXCEPTION 'story clear canonical stage disagrees with original appearance master';
  END IF;

  IF v_required <> 0 AND NOT EXISTS (
    SELECT 1 FROM saomd.story_quest_clears c
    WHERE c.player_id=NEW.player_id AND c.quest_id=v_required
  ) THEN
    RAISE EXCEPTION 'story clear prerequisite has not been cleared';
  END IF;

  IF NEW.clear_kind='battle' THEN
    IF NEW.native_stage_id IS NULL OR NEW.native_stage_id / 100 <> NEW.quest_id THEN
      RAISE EXCEPTION 'battle native stage does not belong to quest';
    END IF;
    v_difficulty := (NEW.native_stage_id % 100)::integer;
    IF NOT EXISTS (
      SELECT 1
      FROM saomd.master_records ql,
           jsonb_array_elements(ql.payload->'levels') level
      WHERE ql.source_name='quest_level'
        AND ql.collection='items'
        AND ql.record_key=NEW.quest_id::text
        AND (level->>'difficulty')::integer=v_difficulty
    ) THEN
      RAISE EXCEPTION 'battle native difficulty is absent from original quest_level';
    END IF;
  ELSIF NEW.native_stage_id IS NOT NULL THEN
    RAISE EXCEPTION 'Story completion must not carry a battle native stage';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS story_quest_clears_integrity ON saomd.story_quest_clears;
CREATE TRIGGER story_quest_clears_integrity
BEFORE INSERT OR UPDATE ON saomd.story_quest_clears
FOR EACH ROW EXECUTE FUNCTION saomd.validate_main_story_clear_row();

CREATE OR REPLACE FUNCTION saomd.validate_main_story_receipt_row()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = saomd, public
AS $$
DECLARE
  v_world bigint;
  v_type text;
  v_kind text;
  v_difficulty integer;
BEGIN
  SELECT q.world_id, q.payload->>'type'
    INTO v_world, v_type
  FROM saomd.quests q
  WHERE q.id=NEW.quest_id AND q.source_name='quest';

  IF v_world IS NULL OR v_world NOT IN (1001,1002,1003) THEN
    RAISE EXCEPTION 'story receipt quest is outside registered main story';
  END IF;

  v_kind := CASE v_type WHEN 'Quest' THEN 'battle'
                        WHEN 'Story' THEN 'story'
                        ELSE NULL END;
  IF v_kind IS NULL OR NEW.clear_kind <> v_kind THEN
    RAISE EXCEPTION 'story receipt kind disagrees with original quest type';
  END IF;

  IF NEW.clear_kind='battle' THEN
    IF NEW.native_stage_id IS NULL OR NEW.native_stage_id / 100 <> NEW.quest_id THEN
      RAISE EXCEPTION 'battle receipt native stage does not belong to quest';
    END IF;
    v_difficulty := (NEW.native_stage_id % 100)::integer;
    IF NOT EXISTS (
      SELECT 1
      FROM saomd.master_records ql,
           jsonb_array_elements(ql.payload->'levels') level
      WHERE ql.source_name='quest_level'
        AND ql.collection='items'
        AND ql.record_key=NEW.quest_id::text
        AND (level->>'difficulty')::integer=v_difficulty
    ) THEN
      RAISE EXCEPTION 'battle receipt difficulty is absent from original quest_level';
    END IF;
  ELSIF NEW.native_stage_id IS NOT NULL THEN
    RAISE EXCEPTION 'Story receipt must not carry a battle native stage';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS story_clear_receipts_integrity ON saomd.story_clear_receipts;
CREATE TRIGGER story_clear_receipts_integrity
BEFORE INSERT OR UPDATE ON saomd.story_clear_receipts
FOR EACH ROW EXECUTE FUNCTION saomd.validate_main_story_receipt_row();

REVOKE ALL ON FUNCTION saomd.validate_main_story_clear_row() FROM PUBLIC;
REVOKE ALL ON FUNCTION saomd.validate_main_story_receipt_row() FROM PUBLIC;
