-- Per-registered-player gate for the first real in-game Scout pilot.
-- Global banner capability and per-player rollout BOTH must be enabled.
-- New/other registered players therefore remain preview-only by default.
CREATE TABLE IF NOT EXISTS saomd.registered_scout_rollout (
  player_id uuid PRIMARY KEY REFERENCES saomd.players(id) ON DELETE CASCADE,
  enabled boolean NOT NULL DEFAULT false,
  max_count smallint NOT NULL DEFAULT 1 CHECK (max_count IN (1, 11)),
  updated_at timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE saomd.registered_scout_rollout IS
 'Explicit per-player allowlist for registered in-game Scout charged-draw pilots. Missing row means preview-only.';
COMMENT ON COLUMN saomd.registered_scout_rollout.max_count IS
 'Largest allowed pull count for a newly submitted registered Scout intent. First live pilot uses 1; later 11x validation may raise to 11.';

ALTER TABLE saomd.registered_scout_rollout ENABLE ROW LEVEL SECURITY;
