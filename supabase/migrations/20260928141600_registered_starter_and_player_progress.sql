-- New auto-registered accounts start with exactly one owned playable character.
-- Build 555: master character 11001 = 1-star Kirito, sprite 1_kirito_11001.
-- Existing manually provisioned legacy accounts (player_code IS NULL) are untouched.
-- Party slots and profile showcases MUST reference this player's owned inventory.
CREATE TABLE IF NOT EXISTS saomd.player_progress (
    player_id uuid PRIMARY KEY REFERENCES saomd.players(id) ON DELETE CASCADE,
    player_rank smallint NOT NULL DEFAULT 1,
    rank_exp bigint NOT NULL DEFAULT 0,
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT player_progress_rank_range CHECK (player_rank BETWEEN 1 AND 255),
    CONSTRAINT player_progress_exp_nonnegative CHECK (rank_exp >= 0)
);
CREATE TABLE IF NOT EXISTS saomd.player_profile (
    player_id uuid PRIMARY KEY REFERENCES saomd.players(id) ON DELETE CASCADE,
    favorite_character_id bigint,
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT player_profile_favorite_owned
        FOREIGN KEY (player_id, favorite_character_id)
        REFERENCES saomd.inventory(player_id, character_id)
        ON DELETE RESTRICT
);
CREATE TABLE IF NOT EXISTS saomd.player_party_slots (
    player_id uuid NOT NULL REFERENCES saomd.players(id) ON DELETE CASCADE,
    slot smallint NOT NULL,
    character_id bigint NOT NULL,
    PRIMARY KEY (player_id, slot),
    CONSTRAINT player_party_slot_range CHECK (slot BETWEEN 1 AND 3),
    CONSTRAINT player_party_no_duplicate_character UNIQUE (player_id, character_id),
    CONSTRAINT player_party_character_owned
        FOREIGN KEY (player_id, character_id)
        REFERENCES saomd.inventory(player_id, character_id)
        ON DELETE RESTRICT
);
-- Keep new tables private: backend service connects to Postgres and verifies
-- the installation bearer before answering. No direct anon inventory grants.
ALTER TABLE saomd.player_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.player_profile ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.player_party_slots ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE saomd.player_progress, saomd.player_profile,
    saomd.player_party_slots FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION saomd.initialize_registered_starter()
RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog, saomd AS $$
BEGIN
    -- The earlier manually created TwinSky234 backend account must not change.
    IF NEW.player_code IS NULL THEN
        RETURN NEW;
    END IF;
    -- The actual player_id is the authenticated backend UUID. 11001 is a
    -- CHARACTER MASTER ID, not a native owned-item ID or bearer credential.
    INSERT INTO saomd.inventory(player_id, character_id, copies, level)
    VALUES (NEW.id, 11001, 1, 1)
    ON CONFLICT (player_id, character_id) DO NOTHING;

    INSERT INTO saomd.player_progress(player_id, player_rank, rank_exp)
    VALUES (NEW.id, 1, 0)
    ON CONFLICT (player_id) DO NOTHING;

    INSERT INTO saomd.player_profile(player_id, favorite_character_id)
    VALUES (NEW.id, 11001)
    ON CONFLICT (player_id) DO NOTHING;

    INSERT INTO saomd.player_party_slots(player_id, slot, character_id)
    VALUES (NEW.id, 1, 11001)
    ON CONFLICT (player_id, slot) DO NOTHING;
    RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_saomd_registered_starter ON saomd.players;
CREATE TRIGGER trg_saomd_registered_starter
AFTER INSERT OR UPDATE OF player_code ON saomd.players
FOR EACH ROW EXECUTE FUNCTION saomd.initialize_registered_starter();

-- One-time additive backfill of accounts already auto-registered before this
-- migration. In the current pilot, exactly one such account exists.
INSERT INTO saomd.inventory(player_id, character_id, copies, level)
SELECT id, 11001, 1, 1 FROM saomd.players WHERE player_code IS NOT NULL
ON CONFLICT (player_id, character_id) DO NOTHING;
INSERT INTO saomd.player_progress(player_id, player_rank, rank_exp)
SELECT id, 1, 0 FROM saomd.players WHERE player_code IS NOT NULL
ON CONFLICT (player_id) DO NOTHING;
INSERT INTO saomd.player_profile(player_id, favorite_character_id)
SELECT id, 11001 FROM saomd.players WHERE player_code IS NOT NULL
ON CONFLICT (player_id) DO NOTHING;
INSERT INTO saomd.player_party_slots(player_id, slot, character_id)
SELECT id, 1, 11001 FROM saomd.players WHERE player_code IS NOT NULL
ON CONFLICT (player_id, slot) DO NOTHING;
