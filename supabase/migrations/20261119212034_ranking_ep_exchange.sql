create table saomd.ranking_ep_exchange_offers (
  pack_id text not null,
  revision bigint not null,
  offer_id text not null check (offer_id ~ '^[a-z0-9][a-z0-9-]{0,119}$'),
  label text not null check (char_length(label) between 1 and 120),
  item_id bigint not null check (item_id between 1 and 2147483647),
  amount integer not null check (amount between 1 and 10000),
  cost_ep integer not null check (cost_ep between 1 and 1000000),
  enabled boolean not null default false,
  primary key (pack_id, revision, offer_id),
  foreign key (pack_id, revision) references saomd.ios_content_packs (id, revision) on delete restrict
);

create table saomd.ranking_ep_exchange_claims (
  player_id uuid not null references saomd.players (id) on delete cascade,
  pack_id text not null,
  revision bigint not null,
  offer_id text not null,
  spent_ep integer not null check (spent_ep between 1 and 1000000),
  receipt jsonb not null check (jsonb_typeof(receipt)='object'),
  created_at timestamptz not null default now(),
  primary key (player_id, pack_id, revision, offer_id),
  foreign key (pack_id, revision, offer_id) references saomd.ranking_ep_exchange_offers on delete restrict
);
alter table saomd.ranking_ep_exchange_offers enable row level security;
alter table saomd.ranking_ep_exchange_claims enable row level security;
revoke all on saomd.ranking_ep_exchange_offers, saomd.ranking_ep_exchange_claims
  from public, anon, authenticated, service_role;

-- Draft: the Gold Medal is used by this event's Medal Scout. The 500 EP
-- price and one redemption per season are reconstructed release settings.
insert into saomd.ranking_ep_exchange_offers (pack_id, revision, offer_id, label, item_id, amount, cost_ep)
select id, revision, 'sd-gold-medal', 'SD Gold Medal', 60023, 1, 500
from saomd.ios_content_packs
where id='ranking-402702-20261120' and revision=1 and kind='ranking' and original_content_id=402702;
