CREATE INDEX IF NOT EXISTS characters_source_idx ON saomd.characters(source_name);
CREATE INDEX IF NOT EXISTS equipment_source_idx ON saomd.equipment(source_name);
CREATE INDEX IF NOT EXISTS quests_source_idx ON saomd.quests(source_name);
