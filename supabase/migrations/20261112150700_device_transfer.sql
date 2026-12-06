alter table saomd.players add column transfer_platform text
  check (transfer_platform in ('ios', 'android'));

create table saomd.device_transfers (
  player_id uuid primary key references saomd.players(id) on delete cascade,
  transfer_id text not null unique check (transfer_id ~ '^[A-F0-9]{20}$'),
  source_platform text not null check (source_platform in ('ios', 'android')),
  source_credential_hash text not null,
  password_salt text not null,
  password_hash text not null,
  packet jsonb,
  expires_at timestamptz not null,
  attempts integer not null default 0 check (attempts between 0 and 8),
  retry_at timestamptz,
  claim_hash text,
  destination_credential_hash text,
  destination_platform text check (destination_platform in ('ios', 'android')),
  preview_diamonds bigint check (preview_diamonds >= 0),
  claim_expires_at timestamptz,
  completed_at timestamptz,
  receipt jsonb
);

alter table saomd.device_transfers enable row level security;
revoke all on saomd.device_transfers from public, anon, authenticated;
