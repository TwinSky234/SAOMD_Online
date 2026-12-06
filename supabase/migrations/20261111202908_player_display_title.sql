alter table saomd.player_profile
  add column display_title_id bigint,
  add column display_title_set_at timestamptz,
  add constraint player_profile_display_title_owned
    foreign key (player_id, display_title_id)
    references saomd.player_titles (player_id, title_id)
    on delete set null (display_title_id);
