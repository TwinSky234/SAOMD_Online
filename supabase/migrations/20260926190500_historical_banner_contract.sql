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
