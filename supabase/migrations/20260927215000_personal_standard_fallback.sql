-- Allow clearly-labelled personal standard fallback Scout contracts.
-- These keep recovered source/art identity for original-client routing but are not historical claims.

ALTER TABLE saomd.banners DROP CONSTRAINT IF EXISTS banners_provenance_check;
ALTER TABLE saomd.banners ADD CONSTRAINT banners_provenance_check
CHECK (provenance IN ('personal','historical_verified','personal_standard_fallback'));

ALTER TABLE saomd.banners DROP CONSTRAINT IF EXISTS banners_historical_contract_check;
ALTER TABLE saomd.banners ADD CONSTRAINT banners_historical_contract_check CHECK (
  (
    provenance='personal'
    AND historical_source_id IS NULL
    AND historical_art_file IS NULL
    AND draw_options IS NULL
  )
  OR
  (
    provenance IN ('historical_verified','personal_standard_fallback')
    AND historical_source_id>0
    AND historical_art_file IS NOT NULL
    AND length(historical_art_file) BETWEEN 1 AND 255
    AND position('/' in historical_art_file)=0
    AND ((draw_options IS NOT NULL)::int + (step_rules IS NOT NULL)::int)=1
  )
);

DROP INDEX IF EXISTS saomd.historical_banner_identity_idx;
CREATE UNIQUE INDEX historical_banner_identity_idx
ON saomd.banners(historical_source_id,historical_art_file)
WHERE provenance IN ('historical_verified','personal_standard_fallback');
