-- Isolated, non-Data-API schema. Application connections own these tables.
CREATE SCHEMA IF NOT EXISTS saomd;
REVOKE ALL ON SCHEMA saomd FROM PUBLIC;
CREATE TABLE IF NOT EXISTS saomd.asset_sources (
 name text PRIMARY KEY, source_sha256 text NOT NULL, schema_sha256 text NOT NULL,
 decoded_sha256 text NOT NULL, metadata jsonb NOT NULL,
 imported_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS saomd.master_records (
 source_name text NOT NULL REFERENCES saomd.asset_sources(name),
 collection text NOT NULL, ordinal integer NOT NULL CHECK (ordinal >= 0),
 record_key text, payload jsonb NOT NULL,
 PRIMARY KEY(source_name,collection,ordinal)
);
CREATE INDEX IF NOT EXISTS master_record_lookup ON saomd.master_records(source_name,record_key);
CREATE TABLE IF NOT EXISTS saomd.characters (
 id bigint PRIMARY KEY, name text NOT NULL, rarity integer NOT NULL CHECK(rarity BETWEEN 0 AND 255),
 attribute integer NOT NULL DEFAULT 0, job integer NOT NULL DEFAULT 0, sprite_image text,
 source_name text NOT NULL REFERENCES saomd.asset_sources(name)
);
CREATE TABLE IF NOT EXISTS saomd.equipment (
 id bigint PRIMARY KEY, name text NOT NULL, rarity integer NOT NULL CHECK(rarity BETWEEN 0 AND 255),
 category integer NOT NULL, image text, source_name text NOT NULL REFERENCES saomd.asset_sources(name)
);
CREATE TABLE IF NOT EXISTS saomd.quests (
 id bigint PRIMARY KEY, name text NOT NULL, world_id bigint, payload jsonb NOT NULL,
 source_name text NOT NULL REFERENCES saomd.asset_sources(name)
);
CREATE TABLE IF NOT EXISTS saomd.players (
 id uuid PRIMARY KEY, display_name text NOT NULL, token_sha256 text NOT NULL UNIQUE,
 diamonds bigint NOT NULL DEFAULT 0 CHECK(diamonds >= 0), created_at timestamptz NOT NULL DEFAULT now()
);
-- Offline disposable-test schema must include the additive auto-registration field.
-- In production the matching change is recorded in migration 20260928115651.
ALTER TABLE saomd.players ADD COLUMN IF NOT EXISTS player_code text;
CREATE UNIQUE INDEX IF NOT EXISTS saomd_players_public_code_uq
 ON saomd.players(player_code) WHERE player_code IS NOT NULL;
CREATE TABLE IF NOT EXISTS saomd.banners (
 id text PRIMARY KEY, name text NOT NULL, cost integer NOT NULL CHECK(cost >= 0),
 active boolean NOT NULL DEFAULT true, starts_at timestamptz, ends_at timestamptz,
 rules_note text NOT NULL, CHECK(ends_at IS NULL OR starts_at IS NULL OR ends_at>starts_at)
);
-- Step definitions are explicit; NULL preserves the normal personal Scout.
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS step_rules jsonb;
-- Default character Scout appears in read-only in-game catalogue even before
-- first actual Android preview verification. Paid registered native draws
-- require a separately enabled server-side feature switch (NO APK rebuild).
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS
 registered_live_draw_enabled boolean NOT NULL DEFAULT false;
-- Historical banners are opt-in and require source-backed exact rules.
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS provenance text NOT NULL DEFAULT 'personal';
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS historical_source_id bigint;
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS historical_art_file text;
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS draw_options jsonb;
DO $$ BEGIN
 IF NOT EXISTS (
   SELECT 1 FROM pg_constraint
   WHERE conname='banners_provenance_check' AND conrelid='saomd.banners'::regclass
 ) THEN
  ALTER TABLE saomd.banners ADD CONSTRAINT banners_provenance_check
   CHECK (provenance IN ('personal','historical_verified'));
 END IF;
 IF NOT EXISTS (
   SELECT 1 FROM pg_constraint
   WHERE conname='banners_historical_contract_check' AND conrelid='saomd.banners'::regclass
 ) THEN
  ALTER TABLE saomd.banners ADD CONSTRAINT banners_historical_contract_check CHECK (
   (provenance='personal' AND historical_source_id IS NULL
    AND historical_art_file IS NULL AND draw_options IS NULL)
   OR
   (provenance='historical_verified' AND historical_source_id>0
    AND historical_art_file IS NOT NULL
    AND length(historical_art_file) BETWEEN 1 AND 255
    AND position('/' in historical_art_file)=0
    AND ((draw_options IS NOT NULL)::int + (step_rules IS NOT NULL)::int)=1)
  );
 END IF;
END $$;
CREATE UNIQUE INDEX IF NOT EXISTS historical_banner_identity_idx
 ON saomd.banners(historical_source_id,historical_art_file)
 WHERE provenance='historical_verified';
CREATE TABLE IF NOT EXISTS saomd.banner_pool (
 banner_id text NOT NULL REFERENCES saomd.banners(id),
 character_id bigint NOT NULL REFERENCES saomd.characters(id),
 weight integer NOT NULL CHECK(weight>0), PRIMARY KEY(banner_id,character_id)
);
CREATE INDEX IF NOT EXISTS pool_character_idx ON saomd.banner_pool(character_id);
CREATE TABLE IF NOT EXISTS saomd.draws (
 id uuid PRIMARY KEY, player_id uuid NOT NULL REFERENCES saomd.players(id),
 request_key text NOT NULL, banner_id text NOT NULL REFERENCES saomd.banners(id),
 pull_count integer NOT NULL CHECK(pull_count IN (1,10,11)), cost bigint NOT NULL CHECK(cost>=0),
 response jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(player_id,request_key)
);
-- Preserve all existing draw rows; extend the accepted personal-use batch size.
ALTER TABLE saomd.draws DROP CONSTRAINT IF EXISTS draws_pull_count_check;
ALTER TABLE saomd.draws ADD CONSTRAINT draws_pull_count_check
 CHECK (pull_count IN (1,10,11));
CREATE INDEX IF NOT EXISTS draws_history_idx ON saomd.draws(player_id,created_at DESC,id);
CREATE INDEX IF NOT EXISTS draws_banner_idx ON saomd.draws(banner_id);
CREATE TABLE IF NOT EXISTS saomd.registered_scout_rollout (
    player_id uuid PRIMARY KEY REFERENCES saomd.players(id) ON DELETE CASCADE,
    enabled boolean NOT NULL DEFAULT false,
    max_count smallint NOT NULL DEFAULT 1 CHECK (max_count IN (1, 11)),
    updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE saomd.registered_scout_rollout ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS saomd.inventory (
 player_id uuid NOT NULL REFERENCES saomd.players(id),
 character_id bigint NOT NULL REFERENCES saomd.characters(id),
 copies bigint NOT NULL CHECK(copies>0), level integer NOT NULL DEFAULT 1 CHECK(level>0),
 PRIMARY KEY(player_id,character_id)
);
CREATE INDEX IF NOT EXISTS inventory_character_idx ON saomd.inventory(character_id);
CREATE TABLE IF NOT EXISTS saomd.item_inventory (
 player_id uuid NOT NULL REFERENCES saomd.players(id) ON DELETE CASCADE,
 item_id bigint NOT NULL CHECK(item_id>0),
 amount bigint NOT NULL DEFAULT 0 CHECK(amount>=0),
 updated_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(player_id,item_id)
);
CREATE INDEX IF NOT EXISTS item_inventory_item_idx ON saomd.item_inventory(item_id);
-- Stable signed-32-bit owned-character IDs for the experimental native adapter.
-- ALTER also upgrades existing local databases initialized before this column.
ALTER TABLE saomd.inventory ADD COLUMN IF NOT EXISTS native_id integer
 GENERATED ALWAYS AS IDENTITY (MINVALUE 1 MAXVALUE 2147483647 NO CYCLE);
CREATE UNIQUE INDEX IF NOT EXISTS inventory_native_id_idx ON saomd.inventory(native_id);
CREATE TABLE IF NOT EXISTS saomd.currency_ledger (
 id uuid PRIMARY KEY, player_id uuid NOT NULL REFERENCES saomd.players(id),
 delta bigint NOT NULL, balance_after bigint NOT NULL CHECK(balance_after>=0),
 reason text NOT NULL, request_key text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(player_id,request_key)
);
CREATE INDEX IF NOT EXISTS ledger_history_idx ON saomd.currency_ledger(player_id,created_at DESC);
CREATE TABLE IF NOT EXISTS saomd.ranking_events (
 id text PRIMARY KEY, name text NOT NULL, master_event_id bigint,
 active boolean NOT NULL DEFAULT true, score_cap bigint NOT NULL CHECK(score_cap>0),
 max_duration_ms bigint NOT NULL CHECK(max_duration_ms>0),
 rules_note text NOT NULL
);
CREATE TABLE IF NOT EXISTS saomd.ranking_runs (
 id uuid PRIMARY KEY, player_id uuid NOT NULL REFERENCES saomd.players(id),
 event_id text NOT NULL REFERENCES saomd.ranking_events(id),
 request_key text NOT NULL, score bigint NOT NULL CHECK(score>=0),
 duration_ms bigint NOT NULL CHECK(duration_ms>0), quest_id bigint REFERENCES saomd.quests(id),
 created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(player_id,request_key)
);
CREATE INDEX IF NOT EXISTS ranking_best_idx ON saomd.ranking_runs(event_id,player_id,score DESC,duration_ms,created_at,id);
CREATE INDEX IF NOT EXISTS ranking_history_idx ON saomd.ranking_runs(player_id,created_at DESC,id);
CREATE INDEX IF NOT EXISTS ranking_quest_idx ON saomd.ranking_runs(quest_id);
CREATE TABLE IF NOT EXISTS saomd.quest_progress (
 player_id uuid NOT NULL REFERENCES saomd.players(id), quest_id bigint NOT NULL REFERENCES saomd.quests(id),
 clear_count bigint NOT NULL CHECK(clear_count>0), best_duration_ms bigint NOT NULL CHECK(best_duration_ms>0),
 last_run_id uuid NOT NULL REFERENCES saomd.ranking_runs(id), PRIMARY KEY(player_id,quest_id)
);
CREATE INDEX IF NOT EXISTS progress_quest_idx ON saomd.quest_progress(quest_id);
CREATE INDEX IF NOT EXISTS progress_last_run_idx ON saomd.quest_progress(last_run_id);
-- Deny direct access from all client roles. The private API connects as owner.
DO $$ DECLARE t record; BEGIN
 FOR t IN SELECT tablename FROM pg_tables WHERE schemaname='saomd' LOOP
  EXECUTE format('ALTER TABLE saomd.%I ENABLE ROW LEVEL SECURITY',t.tablename);
  EXECUTE format('REVOKE ALL ON saomd.%I FROM PUBLIC',t.tablename);
 END LOOP;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='anon') THEN
  REVOKE ALL ON SCHEMA saomd FROM anon;
  REVOKE ALL ON ALL TABLES IN SCHEMA saomd FROM anon;
 END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN
  REVOKE ALL ON SCHEMA saomd FROM authenticated;
  REVOKE ALL ON ALL TABLES IN SCHEMA saomd FROM authenticated;
 END IF;
END $$;
CREATE INDEX IF NOT EXISTS characters_source_idx ON saomd.characters(source_name);
CREATE INDEX IF NOT EXISTS equipment_source_idx ON saomd.equipment(source_name);
CREATE INDEX IF NOT EXISTS quests_source_idx ON saomd.quests(source_name);
