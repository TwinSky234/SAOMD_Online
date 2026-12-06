-- Integration checks only. Every inserted row rolls back, including on error.
-- No player wallet, inventory baseline, formation or progression is updated.
begin;
do $$
declare
  test_owner uuid;
  first_key uuid := gen_random_uuid();
  first_draw uuid := gen_random_uuid();
  other_key uuid := gen_random_uuid();
  other_draw uuid := gen_random_uuid();
  fingerprint text := repeat('a',64);
  rejected boolean := false;
begin
  select id into strict test_owner from saomd.players order by id limit 1;
  begin
    insert into saomd.weapon_scout_draws(player_id,request_key,draw_id,request_fingerprint,request,receipt)
      values(test_owner,first_key,first_draw,fingerprint,'{}','{}');
  exception when check_violation then rejected := true;
  end;
  if not rejected then raise exception 'Missing receipt identity was accepted'; end if;
  insert into saomd.weapon_scout_draws(player_id,request_key,draw_id,request_fingerprint,request,receipt)
    values(test_owner,first_key,first_draw,fingerprint,'{}',jsonb_build_object(
      'owner',test_owner::text,'request_key',first_key::text,'draw_id',first_draw::text,'request_fingerprint',fingerprint));
  rejected := false;
  begin
    insert into saomd.weapon_scout_draws(player_id,request_key,draw_id,request_fingerprint,request,receipt)
      values(test_owner,other_key,other_draw,fingerprint,'{}',jsonb_build_object(
        'owner',test_owner::text,'request_key',other_key::text,'draw_id',other_draw::text,'request_fingerprint',fingerprint));
  exception when unique_violation then rejected := true;
  end;
  if not rejected then raise exception 'Second pending receipt was accepted'; end if;
  rejected := false;
  begin
    insert into saomd.weapon_scout_inventory(player_id,native_id,master_equipment_id,draw_id)
      values(test_owner,2147483647,2147483647,first_draw);
  exception when foreign_key_violation then rejected := true;
  end;
  if not rejected then raise exception 'Missing equipment master was accepted'; end if;
  rejected := false;
  begin
    update saomd.weapon_scout_draws set acknowledged_at=now()
      where player_id=test_owner and request_key=first_key;
  exception when check_violation then rejected := true;
  end;
  if not rejected then raise exception 'Acknowledgement without readback digest was accepted'; end if;
end $$;
rollback;
