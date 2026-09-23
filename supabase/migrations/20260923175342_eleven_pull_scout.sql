-- Preserve all existing draw rows; extend the accepted personal-use batch size.
ALTER TABLE saomd.draws DROP CONSTRAINT IF EXISTS draws_pull_count_check;
ALTER TABLE saomd.draws ADD CONSTRAINT draws_pull_count_check
 CHECK (pull_count IN (1,10,11));
