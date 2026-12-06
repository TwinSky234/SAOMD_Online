-- Add stable positive signed-32-bit IDs without changing player/master keys.
-- Existing inventory rows are backfilled by the identity column's sequence.
ALTER TABLE saomd.inventory ADD COLUMN IF NOT EXISTS native_id integer
 GENERATED ALWAYS AS IDENTITY (MINVALUE 1 MAXVALUE 2147483647 NO CYCLE);
CREATE UNIQUE INDEX IF NOT EXISTS inventory_native_id_idx ON saomd.inventory(native_id);
-- Existing private-schema permissions and inventory RLS remain in force.
