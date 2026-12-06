-- Enable the reconstructed weapon capability only for existing registered
-- accounts already allowed to use character Scout and bound to a wire ID.
-- This does not draw, top up, register a player, or change progression/parties.
begin;
do $$
declare
  table_name text;
  signature text;
  before_state jsonb := '{}'::jsonb;
  protected_tables text[] := array['players','inventory','player_profile',
    'player_party_slots','player_formation_revisions','player_progress',
    'quest_progress','story_quest_clears','item_inventory','player_titles'];
begin
  foreach table_name in array protected_tables loop
    execute format('select md5(coalesce(jsonb_agg(to_jsonb(t) order by to_jsonb(t)::text)::text,''[]'')) from saomd.%I t',table_name) into signature;
    before_state := before_state || jsonb_build_object(table_name,signature);
  end loop;
  insert into saomd.weapon_scout_rollout(player_id,enabled,max_count)
    select p.id,true,r.max_count from saomd.players p
    join saomd.registered_scout_rollout r on r.player_id=p.id
    join saomd.multiplayer_identities i on i.player_id=p.id
    where p.player_code is not null and r.enabled and r.max_count in (1,11)
    on conflict(player_id) do update set enabled=excluded.enabled,
      max_count=excluded.max_count,updated_at=now();
  foreach table_name in array protected_tables loop
    execute format('select md5(coalesce(jsonb_agg(to_jsonb(t) order by to_jsonb(t)::text)::text,''[]'')) from saomd.%I t',table_name) into signature;
    if before_state->>table_name is distinct from signature then
      raise exception 'Protected account state changed: %',table_name;
    end if;
  end loop;
end $$;
commit;
