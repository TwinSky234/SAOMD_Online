alter table saomd.ranking_event_attempts
  add column damage_dealt integer check (damage_dealt > 0),
  add column damage_taken integer check (damage_taken >= 0),
  add column damage_score integer check (damage_score >= 0),
  add constraint ranking_event_attempts_complete_combat
    check (num_nonnulls(damage_dealt, damage_taken, damage_score) in (0, 3));
