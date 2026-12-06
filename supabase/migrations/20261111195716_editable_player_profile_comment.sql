alter table saomd.players
  add column profile_comment text check (octet_length(profile_comment) <= 256);
