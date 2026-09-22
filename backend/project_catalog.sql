INSERT INTO saomd.characters(id,name,rarity,attribute,job,sprite_image,source_name)
                    SELECT DISTINCT ON ((payload->>'id')::bigint) (payload->>'id')::bigint,
                    coalesce(payload->>'name',''),(payload->>'rarity')::integer,
                    coalesce((payload->>'attribute')::integer,0),coalesce((payload->>'job')::integer,0),payload->>'sprite_image',source_name
                    FROM saomd.master_records WHERE source_name='character' AND collection='items'
                    ORDER BY (payload->>'id')::bigint,ordinal DESC
                    ON CONFLICT(id) DO UPDATE SET name=excluded.name,rarity=excluded.rarity,attribute=excluded.attribute,
                    job=excluded.job,sprite_image=excluded.sprite_image,source_name=excluded.source_name;

INSERT INTO saomd.equipment(id,name,rarity,category,image,source_name)
                    SELECT DISTINCT ON ((payload->>'id')::bigint) (payload->>'id')::bigint,
                    coalesce(payload->>'name',''),(payload->>'rarity')::integer,(payload->>'category')::integer,payload->>'image',source_name
                    FROM saomd.master_records WHERE source_name='equipment' AND collection='equipments'
                    ORDER BY (payload->>'id')::bigint,ordinal DESC
                    ON CONFLICT(id) DO UPDATE SET name=excluded.name,rarity=excluded.rarity,category=excluded.category,
                    image=excluded.image,source_name=excluded.source_name;

INSERT INTO saomd.quests(id,name,world_id,payload,source_name)
                    SELECT DISTINCT ON ((payload->>'quest_id')::bigint) (payload->>'quest_id')::bigint,
                    coalesce(payload->>'name',''),(payload->>'world_id')::bigint,payload,source_name
                    FROM saomd.master_records WHERE source_name='quest' AND collection='items'
                    ORDER BY (payload->>'quest_id')::bigint,ordinal DESC
                    ON CONFLICT(id) DO UPDATE SET name=excluded.name,world_id=excluded.world_id,payload=excluded.payload,
                    source_name=excluded.source_name;

INSERT INTO saomd.banners(id,name,cost,rules_note) VALUES('personal-all-4plus','Personal archive scout (4+)',25,'Experimental personal pool: every imported rarity 4+ character has equal weight; independent pulls; no pity, guarantee, step-up or official rates.') ON CONFLICT(id) DO NOTHING;

INSERT INTO saomd.banner_pool(banner_id,character_id,weight) SELECT 'personal-all-4plus',id,1 FROM saomd.characters WHERE rarity>=4 ON CONFLICT DO NOTHING;

INSERT INTO saomd.ranking_events(id,name,score_cap,max_duration_ms,rules_note) VALUES('personal-freeplay','Solo practice records',1000000000,86400000,'Client-reported personal score, higher is better; equal scores use shorter duration. No original score formula or battle validation is claimed.') ON CONFLICT(id) DO NOTHING;
