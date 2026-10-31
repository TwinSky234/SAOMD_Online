-- Additive content scheduling only. Never changes player or formation tables.
CREATE TABLE saomd.ios_content_packs (
 id text NOT NULL CHECK (id ~ '^[a-z0-9][a-z0-9_-]{0,95}$'),
 revision bigint NOT NULL CHECK (revision > 0),
 kind text NOT NULL CHECK (kind IN ('core','tutorial','main','extra','event','scout','ranking','exchange')),
 original_content_id bigint CHECK (original_content_id > 0),
 source_sha256 text NOT NULL CHECK (source_sha256 ~ '^[a-f0-9]{64}$'),
 min_client_build integer NOT NULL CHECK (min_client_build > 0),
 max_client_build integer NOT NULL CHECK (max_client_build >= min_client_build),
 status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','retired')),
 enabled boolean NOT NULL DEFAULT false,
 starts_at timestamptz,
 ends_at timestamptz,
 dependencies_verified boolean NOT NULL DEFAULT false,
 dependencies text[] NOT NULL DEFAULT '{}',
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY (id,revision),
 CHECK ((kind IN ('core','tutorial','main','extra') AND starts_at IS NULL AND ends_at IS NULL)
     OR (kind IN ('event','scout','ranking','exchange') AND starts_at IS NOT NULL AND ends_at IS NOT NULL AND starts_at < ends_at)),
 CHECK (cardinality(dependencies) <= 128),
 CHECK (array_position(dependencies,NULL) IS NULL)
);
CREATE INDEX ios_content_packs_published_idx ON saomd.ios_content_packs(id,revision DESC) WHERE status='published';

CREATE TABLE saomd.ios_content_pack_files (
 pack_id text NOT NULL,
 revision bigint NOT NULL,
 logical_path text NOT NULL CHECK (
  length(logical_path) BETWEEN 4 AND 1024 AND logical_path ~ '^en/[A-Za-z0-9_./-]+$'
  AND logical_path !~ '(^|/)[.]{1,2}(/|$)' AND logical_path !~ '//' AND right(logical_path,1)<>'/'),
 byte_size bigint NOT NULL CHECK (byte_size BETWEEN 1 AND 536870912),
 sha256 text NOT NULL CHECK (sha256 ~ '^[a-f0-9]{64}$'),
 PRIMARY KEY (pack_id,revision,logical_path),
 FOREIGN KEY (pack_id,revision) REFERENCES saomd.ios_content_packs(id,revision) ON DELETE RESTRICT
);
ALTER TABLE saomd.ios_content_packs ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.ios_content_pack_files ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON saomd.ios_content_packs,saomd.ios_content_pack_files FROM PUBLIC,anon,authenticated;
-- Only the trusted Edge Function's server-side database connection reads these.
-- No archive events are published automatically, and no dates are fabricated.
