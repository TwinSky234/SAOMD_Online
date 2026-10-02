-- P4.34 source-only story progression persistence.
-- DO NOT apply to production until the Android quest-clear callback is proven.
-- This table records only the first authenticated clear used for story unlocks.
-- Ranking/event runs remain in saomd.quest_progress and are not repurposed.

CREATE TABLE IF NOT EXISTS saomd.story_quest_clears (
    player_id uuid NOT NULL REFERENCES saomd.players(id) ON DELETE CASCADE,
    quest_id bigint NOT NULL REFERENCES saomd.quests(id) ON DELETE RESTRICT,
    stage_id bigint NOT NULL,
    request_key text NOT NULL,
    first_cleared_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (player_id, quest_id),
    CONSTRAINT story_quest_clear_request_unique UNIQUE (player_id, request_key),
    CONSTRAINT story_quest_clear_stage_positive CHECK (stage_id > 0),
    CONSTRAINT story_quest_clear_request_format
      CHECK (request_key ~ '^quest_[A-Za-z0-9_-]{16,80}$')
);

CREATE INDEX IF NOT EXISTS story_quest_clears_quest_idx
    ON saomd.story_quest_clears(quest_id);

ALTER TABLE saomd.story_quest_clears ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE saomd.story_quest_clears FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE saomd.story_quest_clears IS
'First authenticated story quest clears used for original build-555 quest prerequisite and feature release restoration. Source-only P4.34 until Android clear callback is verified.';
