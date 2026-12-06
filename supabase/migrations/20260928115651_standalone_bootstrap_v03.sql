-- SAOMD standalone v0.3, additive-only. No accounts or banners are changed.
ALTER TABLE saomd.players ADD COLUMN IF NOT EXISTS player_code text;
CREATE UNIQUE INDEX IF NOT EXISTS saomd_players_public_code_uq
 ON saomd.players(player_code) WHERE player_code IS NOT NULL;

CREATE TABLE IF NOT EXISTS saomd.registration_quota (
 bucket_sha256 text NOT NULL CHECK (bucket_sha256 ~ '^[0-9a-f]{64}$'),
 window_start timestamptz NOT NULL,
 hits integer NOT NULL DEFAULT 0 CHECK (hits >= 0),
 PRIMARY KEY(bucket_sha256, window_start)
);

CREATE TABLE IF NOT EXISTS saomd.content_releases (
 channel text NOT NULL CHECK (channel IN ('pilot','stable')),
 revision bigint NOT NULL CHECK (revision > 0),
 min_client_build integer NOT NULL CHECK (min_client_build > 0),
 max_client_build integer CHECK (max_client_build IS NULL OR max_client_build >= min_client_build),
 required boolean NOT NULL DEFAULT false,
 status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','retired')),
 created_at timestamptz NOT NULL DEFAULT now(),
 published_at timestamptz,
 PRIMARY KEY(channel, revision),
 CHECK (status <> 'published' OR published_at IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS saomd_content_release_active_idx
 ON saomd.content_releases(channel,revision DESC) WHERE status = 'published';

CREATE TABLE IF NOT EXISTS saomd.content_files (
 channel text NOT NULL,
 revision bigint NOT NULL,
 logical_path text NOT NULL CHECK (
   length(logical_path) BETWEEN 1 AND 180 AND
   logical_path ~ '^[A-Za-z0-9_./-]+$' AND
   logical_path !~ '(^|/)[.]{1,2}(/|$)' AND
   left(logical_path,1) <> '/'
 ),
 storage_key text NOT NULL CHECK (
   length(storage_key) BETWEEN 1 AND 220 AND
   storage_key ~ '^[A-Za-z0-9_./-]+$' AND
   storage_key !~ '(^|/)[.]{1,2}(/|$)' AND
   left(storage_key,1) <> '/'
 ),
 byte_size bigint NOT NULL CHECK (byte_size BETWEEN 1 AND 2147483647),
 sha256 text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
 media_type text NOT NULL DEFAULT 'application/octet-stream',
 PRIMARY KEY(channel,revision,logical_path),
 FOREIGN KEY(channel,revision) REFERENCES saomd.content_releases(channel,revision) ON DELETE RESTRICT
);

-- Edge Function accesses these privately through a server-side SQL connection.
ALTER TABLE saomd.registration_quota ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.content_releases ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.content_files ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON saomd.registration_quota, saomd.content_releases, saomd.content_files FROM PUBLIC, anon, authenticated;
