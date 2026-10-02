-- Registered MAIN STORY progression persistence for original SAOMD build555.
-- Authoritative scope is SAO/ALO/GGO only (world_id 1001/1002/1003).
-- Event/ranking progress remains separate and is never inferred as story clear.

CREATE TABLE IF NOT EXISTS saomd.story_quest_clears (
    player_id uuid NOT NULL REFERENCES saomd.players(id) ON DELETE CASCADE,
    quest_id bigint NOT NULL REFERENCES saomd.quests(id) ON DELETE RESTRICT,
    canonical_stage_id bigint NOT NULL,
    native_stage_id bigint,
    clear_kind text NOT NULL,
    request_key text NOT NULL,
    client_build integer NOT NULL DEFAULT 555,
    first_cleared_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (player_id, quest_id),
    CONSTRAINT story_quest_clear_request_unique UNIQUE (player_id, request_key),
    CONSTRAINT story_quest_clear_stage_positive CHECK (canonical_stage_id > 0),
    CONSTRAINT story_quest_clear_native_stage_positive
      CHECK (native_stage_id IS NULL OR native_stage_id > 0),
    CONSTRAINT story_quest_clear_kind CHECK (clear_kind IN ('battle','story')),
    CONSTRAINT story_quest_clear_kind_stage CHECK (
      (clear_kind='battle' AND native_stage_id IS NOT NULL) OR
      (clear_kind='story' AND native_stage_id IS NULL)
    ),
    CONSTRAINT story_quest_clear_request_format
      CHECK (request_key ~ '^story_[A-Za-z0-9_-]{20,90}$'),
    CONSTRAINT story_quest_clear_build CHECK (client_build = 555)
);

CREATE INDEX IF NOT EXISTS story_quest_clears_quest_idx
    ON saomd.story_quest_clears(quest_id);

CREATE TABLE IF NOT EXISTS saomd.story_clear_receipts (
    player_id uuid NOT NULL REFERENCES saomd.players(id) ON DELETE CASCADE,
    request_key text NOT NULL,
    quest_id bigint NOT NULL REFERENCES saomd.quests(id) ON DELETE RESTRICT,
    native_stage_id bigint,
    clear_kind text NOT NULL,
    acknowledged_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (player_id, request_key),
    CONSTRAINT story_clear_receipt_request_format
      CHECK (request_key ~ '^story_[A-Za-z0-9_-]{20,90}$'),
    CONSTRAINT story_clear_receipt_kind CHECK (clear_kind IN ('battle','story')),
    CONSTRAINT story_clear_receipt_native_stage_positive
      CHECK (native_stage_id IS NULL OR native_stage_id > 0),
    CONSTRAINT story_clear_receipt_kind_stage CHECK (
      (clear_kind='battle' AND native_stage_id IS NOT NULL) OR
      (clear_kind='story' AND native_stage_id IS NULL)
    )
);

CREATE INDEX IF NOT EXISTS story_clear_receipts_quest_idx
    ON saomd.story_clear_receipts(player_id,quest_id);

ALTER TABLE saomd.story_quest_clears ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.story_clear_receipts ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE saomd.story_quest_clears FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE saomd.story_clear_receipts FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE saomd.story_quest_clears IS
'First authenticated MAIN STORY clear/read per registered player. Original quest_appearance prerequisites determine unlocks.';
COMMENT ON COLUMN saomd.story_quest_clears.canonical_stage_id IS
'Original first-unlock quest_appearance stage selected server-side; never trusted from client.';
COMMENT ON COLUMN saomd.story_quest_clears.native_stage_id IS
'Observed original runtime stage for battle audit only; null for Story read completion.';
COMMENT ON TABLE saomd.story_clear_receipts IS
'Idempotency receipts for accepted or already-cleared registered MAIN STORY completion requests.';
