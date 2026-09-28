-- Registration starter is a one-time grant, not a permanent party/favourite rule.
-- Preserve all existing players, owned characters, current party, and profile.
-- Applied additively after 20260928140807_registered_starter_and_player_progress.

CREATE TABLE IF NOT EXISTS saomd.registered_starter_grants (
    player_id uuid PRIMARY KEY REFERENCES saomd.players(id) ON DELETE CASCADE,
    granted_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE saomd.registered_starter_grants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE saomd.registered_starter_grants FROM PUBLIC, anon, authenticated;

-- Mark already registered accounts AS ALREADY GRANTED. Critically this backfill
-- does not issue any character, alter party slot 1, favourite or wallet.
INSERT INTO saomd.registered_starter_grants(player_id)
SELECT id FROM saomd.players WHERE player_code IS NOT NULL
ON CONFLICT (player_id) DO NOTHING;

-- Optimistic concurrency token shared by party and favourite writes. A stale
-- device cannot silently overwrite the more recent saved formation.
CREATE TABLE IF NOT EXISTS saomd.player_formation_revisions (
    player_id uuid PRIMARY KEY REFERENCES saomd.players(id) ON DELETE CASCADE,
    revision bigint NOT NULL DEFAULT 1
        CHECK (revision BETWEEN 1 AND 9007199254740990),
    updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE saomd.player_formation_revisions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE saomd.player_formation_revisions FROM PUBLIC, anon, authenticated;

INSERT INTO saomd.player_formation_revisions(player_id, revision)
SELECT p.id, 1 FROM saomd.players p
JOIN saomd.registered_starter_grants g ON g.player_id=p.id
ON CONFLICT (player_id) DO NOTHING;

CREATE OR REPLACE FUNCTION saomd.initialize_registered_starter()
RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog, saomd AS $$
DECLARE
    v_granted uuid;
BEGIN
    IF NEW.player_code IS NULL THEN
        RETURN NEW;
    END IF;

    -- Registration may set player_code in a second step (NULL -> non-NULL).
    -- Subsequent changes to an already registered public code never re-seed.
    IF TG_OP = 'UPDATE' THEN
        IF OLD.player_code IS NOT NULL THEN
            RETURN NEW;
        END IF;
    END IF;

    -- Prevent accidentally converting a populated manual/legacy account into
    -- a fresh registered player (which would mix it with DummyDriver content).
    IF EXISTS (SELECT 1 FROM saomd.inventory WHERE player_id = NEW.id) THEN
        RAISE EXCEPTION 'Already populated player cannot receive registration starter';
    END IF;

    -- This marker is written in the SAME transaction as the actual initial
    -- grants. A retry/duplicate invocation cannot create another starter.
    INSERT INTO saomd.registered_starter_grants(player_id)
    VALUES (NEW.id)
    ON CONFLICT (player_id) DO NOTHING
    RETURNING player_id INTO v_granted;
    IF v_granted IS NULL THEN
        RETURN NEW;
    END IF;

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

    INSERT INTO saomd.player_formation_revisions(player_id, revision)
    VALUES (NEW.id, 1)
    ON CONFLICT (player_id) DO NOTHING;

    RETURN NEW;
END;
$$;

COMMENT ON TABLE saomd.registered_starter_grants IS
    'One-time registration event; never use a player-code update or login to re-seed Party slot1.';
COMMENT ON TABLE saomd.player_formation_revisions IS
    'Monotonic optimistic concurrency revision for authenticated owned-party and favourite edits.';
