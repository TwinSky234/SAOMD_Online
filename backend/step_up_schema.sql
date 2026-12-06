-- Additive hosted step-up support. Existing banners keep their normal rules.
ALTER TABLE saomd.banners ADD COLUMN IF NOT EXISTS step_rules jsonb;
-- Player-row locking serializes draws. Completed steps are derived from immutable
-- draw rows, so debit, inventory, retry response and progression commit together.
-- Do not change rules in-place after activation; create a new banner ID/version.
