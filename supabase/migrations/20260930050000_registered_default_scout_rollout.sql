-- M8 default character Scout first: a server-side read-only / charged-draw
-- release switch, independent from the existing banner.active (visibility).
-- Crucially, migrating the LIVE DB must not enable a charged draw on any
-- registered player's phone/BlueStacks before an in-game read-only pilot.
-- A fully tested explicit admin rollout may later set this flag true without
-- needing another APK/redeploy of the Android original native Scout engine.
ALTER TABLE saomd.banners
 ADD COLUMN IF NOT EXISTS registered_live_draw_enabled boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN saomd.banners.registered_live_draw_enabled IS
 'M8 default banner native charged-draw release gate. FALSE on migration; enable only after in-game preview and original verifier/native result checks. Legacy draw protocol remains separate.';

-- Do not UPDATE existing values here. The new NOT NULL DEFAULT FALSE
-- initializes old rows, while a repeat/in-place schema sync must preserve
-- any later explicitly authorized true rollout.
