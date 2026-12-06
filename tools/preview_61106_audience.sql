create table if not exists saomd.ios_preview_audience (
  pack_id text primary key check (pack_id like 'preview-61106-%'),
  player_id uuid not null references saomd.players(id) on delete cascade
);
alter table saomd.ios_preview_audience enable row level security;
revoke all on saomd.ios_preview_audience from public, anon, authenticated;
