CREATE TABLE IF NOT EXISTS saomd.import_jobs(id uuid PRIMARY KEY, token_sha256 text NOT NULL, expires_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE IF NOT EXISTS saomd.import_batches(job_id uuid NOT NULL REFERENCES saomd.import_jobs(id), batch_index integer NOT NULL, sha256 text NOT NULL, row_count integer NOT NULL CHECK(row_count>0), completed_at timestamptz, PRIMARY KEY(job_id,batch_index), UNIQUE(job_id,sha256));
ALTER TABLE saomd.import_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE saomd.import_batches ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON saomd.import_jobs,saomd.import_batches FROM PUBLIC,anon,authenticated;
