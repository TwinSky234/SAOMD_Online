CREATE TABLE IF NOT EXISTS saomd.item_inventory (
 player_id uuid NOT NULL REFERENCES saomd.players(id) ON DELETE CASCADE,
 item_id bigint NOT NULL CHECK(item_id>0),
 amount bigint NOT NULL DEFAULT 0 CHECK(amount>=0),
 updated_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(player_id,item_id)
);

CREATE INDEX IF NOT EXISTS item_inventory_item_idx
 ON saomd.item_inventory(item_id);

ALTER TABLE saomd.item_inventory ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON saomd.item_inventory FROM PUBLIC;

DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='anon') THEN
  REVOKE ALL ON saomd.item_inventory FROM anon;
 END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='authenticated') THEN
  REVOKE ALL ON saomd.item_inventory FROM authenticated;
 END IF;
END $$;
