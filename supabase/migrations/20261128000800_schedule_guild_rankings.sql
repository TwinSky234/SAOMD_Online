-- Guild Ranking weekly rotation for build 61104 and above.
-- Confirm that the 16 content-addressed public banners and eight resource-patch
-- aliases in this folder have been uploaded and served before applying.
-- This transaction schedules guild ranking only. It never changes an existing
-- season, a player record, a pool or reward definitions.

set local lock_timeout = '5s';
set local statement_timeout = '20s';

create temporary table planned_guild_ranking (
  id text primary key,
  event_id bigint not null unique,
  title text not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  battles integer not null,
  placements integer not null,
  aliased_header boolean not null,
  banner_path text not null,
  banner_sha text not null,
  banner_bytes integer not null,
  top_path text not null,
  top_sha text not null,
  top_bytes bigint not null
) on commit drop;
insert into planned_guild_ranking values
  ('guild-ranking-490101-20261213', 490101, 'The Beast Lords in League', '2026-12-13T00:00:00+00:00', '2026-12-20T00:00:00+00:00', 7, 11, false, 'en/images/event/4901/4901_banner.png', '71da76df8b32ceab3f3118fba7cba2f1e22d6b2ac701d17d74ccddd7b0d10c93', 67305, 'en/images/event/4901/4901_top.png', '39be7bc52ae844667e8eefddeef83376ea0c5527332dc001cc83154170cd0dc8', 135131),
  ('guild-ranking-490201-20261220', 490201, 'The Order of the Immortal', '2026-12-20T00:00:00+00:00', '2026-12-27T00:00:00+00:00', 5, 11, false, 'en/images/event/4902/4902_banner.png', '710bad8525b6d2ca5b5f792b2d4b29d0214d8988d5ab8bcf808777ce4096986e', 71147, 'en/images/event/4902/4902_top.png', 'a777a7b7eda99d36d96eb3a1a58e7950cad67937f49b10f9f4f3e2da33db5be1', 143806),
  ('guild-ranking-490301-20261227', 490301, 'Dragons'' Den', '2026-12-27T00:00:00+00:00', '2027-01-03T00:00:00+00:00', 5, 11, false, 'en/images/event/4903/4903_banner.png', '043eb89e9261f142307049db30b8f17ff91afc5031034dc608f1b051e8e25dda', 75772, 'en/images/event/4903/4903_top.png', '6464202bd6e595b71e6d64b7d4f78b3214f39ae3dcad80400f60e48461fca92e', 135456),
  ('guild-ranking-490401-20270103', 490401, 'Gunners in the Battlefield', '2027-01-03T00:00:00+00:00', '2027-01-10T00:00:00+00:00', 5, 11, false, 'en/images/event/4904/4904_banner.png', 'c969240b59954d26c754a17dba0ba024fa284aac2ee11d0e7ad341aef6571c72', 74712, 'en/images/event/4904/4904_top.png', '82f869b687e50f73519cf38c93ebf65b0b47abd5047b98ba87cc26bace65f2dd', 146761),
  ('guild-ranking-490501-20270110', 490501, 'The Wicked Witch and Her Monsters in Rain', '2027-01-10T00:00:00+00:00', '2027-01-17T00:00:00+00:00', 5, 11, false, 'en/images/event/4905/4905_banner.png', '7ec9752ec6611abd18803c2ba0d9c3f1ca64da2e49e9c7b4032c2c2fdc24027e', 78561, 'en/images/event/4905/4905_top.png', 'fb0b480a6b41fd3d64888c485813b7cdd4882e79bcb629c70f4d9941b75a2e17', 153755),
  ('guild-ranking-490601-20270117', 490601, 'Knights in Triumph', '2027-01-17T00:00:00+00:00', '2027-01-24T00:00:00+00:00', 5, 11, false, 'en/images/event/4906/4906_banner.png', '1b267a14257fd2ddaf88271dc99a0b5f0b97b74a3a01c90911aa801ecad08888', 74407, 'en/images/event/4906/4906_top.png', 'be8cb0a6bb71b00b11ab216f9360ce79b43348f84385065166a363edc07139c2', 139647),
  ('guild-ranking-490701-20270124', 490701, 'Kama Doll and Shadows', '2027-01-24T00:00:00+00:00', '2027-01-31T00:00:00+00:00', 5, 11, false, 'en/images/event/4907/4907_banner.png', '82fec0f6b9496fc63cf03e311e069e7cc5741f959745e8903f8d5d6cf207055a', 71957, 'en/images/event/4907/4907_top.png', '84cb2e882b18a64f846bc805cf3b50c5ae91d49334b05893ab5428e0c27b9c26', 132844),
  ('guild-ranking-490801-20270131', 490801, 'Indomitable Twin Knights', '2027-01-31T00:00:00+00:00', '2027-02-07T00:00:00+00:00', 5, 11, false, 'en/images/event/4908/4908_banner.png', '8a30dbb8cd6e195a118de4be450002912ac449a9c5b88c772988e8ef2c04f9cd', 76603, 'en/images/event/4908/4908_top.png', '52255565c179cf9df99f575d889f725a7ce3b897366dc69dfcf542ef882590e8', 146144),
  ('guild-ranking-490901-20270207', 490901, 'Howl of the Beasts', '2027-02-07T00:00:00+00:00', '2027-02-14T00:00:00+00:00', 5, 11, true, 'en/images/event/4909/4909_banner.png', '3c0a501b62eec86e81ec0a01ecb2def1afce92b2918b9ccfa3118ea1b57f1b30', 70857, 'en/images/event/4909/4909_top.png', '3c0a501b62eec86e81ec0a01ecb2def1afce92b2918b9ccfa3118ea1b57f1b30', 70857),
  ('guild-ranking-491001-20270214', 491001, 'Shattering Silence: The Fighting Dogs'' Wild Attack', '2027-02-14T00:00:00+00:00', '2027-02-21T00:00:00+00:00', 5, 11, true, 'en/images/event/4910/4910_banner.png', '172b31d3b34b4f613c7db642eb665f193d0a7b54b32b0b10395c483ac5c87635', 71304, 'en/images/event/4910/4910_top.png', '172b31d3b34b4f613c7db642eb665f193d0a7b54b32b0b10395c483ac5c87635', 71304),
  ('guild-ranking-491101-20270221', 491101, 'Knight in the Impregnable Old Fortress', '2027-02-21T00:00:00+00:00', '2027-02-28T00:00:00+00:00', 5, 11, true, 'en/images/event/4911/4911_banner.png', 'ff65c6685631dc8b57e83d659ec19f7daaf2c8f6dc59bfcf9ef90b0e8cec740e', 75311, 'en/images/event/4911/4911_top.png', 'ff65c6685631dc8b57e83d659ec19f7daaf2c8f6dc59bfcf9ef90b0e8cec740e', 75311),
  ('guild-ranking-491201-20270228', 491201, 'Ravenous Darkness Piercing Blue Skies', '2027-02-28T00:00:00+00:00', '2027-03-07T00:00:00+00:00', 4, 11, true, 'en/images/event/4912/4912_banner.png', '4569fa1a68de3967e4e2d06c1e62141f4ae17e12daee25088faaf574d651b4fe', 83431, 'en/images/event/4912/4912_top.png', '4569fa1a68de3967e4e2d06c1e62141f4ae17e12daee25088faaf574d651b4fe', 83431),
  ('guild-ranking-491301-20270307', 491301, 'Kama Doll Returns!', '2027-03-07T00:00:00+00:00', '2027-03-14T00:00:00+00:00', 4, 11, true, 'en/images/event/4913/4913_banner.png', '5711427c62e3f58d41bdeb2733cf6cf7b9df7f5ec832c3b814dc1385493cf595', 72858, 'en/images/event/4913/4913_top.png', '5711427c62e3f58d41bdeb2733cf6cf7b9df7f5ec832c3b814dc1385493cf595', 72858),
  ('guild-ranking-491401-20270314', 491401, 'Onslaught of the Mechanical Dragon in the Wilderness', '2027-03-14T00:00:00+00:00', '2027-03-21T00:00:00+00:00', 4, 11, true, 'en/images/event/4914/4914_banner.png', 'ade304662bcdc557ec69096a3f70bd764fcfac2e8ae99b51ece9fa43e885a652', 74731, 'en/images/event/4914/4914_top.png', 'ade304662bcdc557ec69096a3f70bd764fcfac2e8ae99b51ece9fa43e885a652', 74731),
  ('guild-ranking-491501-20270321', 491501, 'High Sea Pirate Battle', '2027-03-21T00:00:00+00:00', '2027-03-28T00:00:00+00:00', 4, 11, true, 'en/images/event/4915/4915_banner.png', '338a0441c6bdf0e4e00e52069960a76f997f3de662ec8a11641a4c63e77a1b22', 77208, 'en/images/event/4915/4915_top.png', '338a0441c6bdf0e4e00e52069960a76f997f3de662ec8a11641a4c63e77a1b22', 77208),
  ('guild-ranking-491601-20270328', 491601, 'Shattering Silence: The Fighting Dogs Return', '2027-03-28T00:00:00+00:00', '2027-04-04T00:00:00+00:00', 4, 11, true, 'en/images/event/4916/4916_banner.png', 'dd89eecc37fbfb9e7b06677ad03148e5d3b60228c65c78ac34dc6b23655348a6', 71091, 'en/images/event/4916/4916_top.png', 'dd89eecc37fbfb9e7b06677ad03148e5d3b60228c65c78ac34dc6b23655348a6', 71091);

-- Serialize the overlap check against other scheduling writes.
lock table saomd.event_rotation_art, saomd.ios_content_packs,
    saomd.ios_content_pack_files in share row exclusive mode;

do $guard$
begin
  if to_regclass('saomd.guild_ranking_runs') is null
    or to_regclass('saomd.guild_event_standings') is null
    or to_regprocedure('saomd.close_guild_ranking_events()') is null then
    raise exception 'Guild Ranking application and reward ledgers must be deployed';
  end if;
  if (select count(*) from planned_guild_ranking) <> 16
    or (select sum(battles) from planned_guild_ranking) <> 77
    or (select count(*) from planned_guild_ranking where aliased_header) <> 8
    or exists (
      select 1 from planned_guild_ranking d where d.ends_at <> d.starts_at + interval '7 days'
      or d.banner_path = d.top_path
      or (d.aliased_header and (d.banner_sha,d.banner_bytes) is distinct from (d.top_sha,d.top_bytes))
    ) then raise exception 'Invalid guild rotation plan'; end if;

  if exists (
    select 1 from planned_guild_ranking d
    where not exists (
      select 1 from saomd.master_records e
      join saomd.asset_sources ea on ea.name=e.source_name
        and ea.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
      join saomd.master_records q on q.source_name='event_quest_score' and q.collection='items'
        and q.record_key=e.record_key
      join saomd.asset_sources qa on qa.name=q.source_name
        and qa.source_sha256='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
      join saomd.master_records g on g.source_name='event_guild_score' and g.collection='f000'
        and g.payload->>'f000'=e.record_key
      join saomd.asset_sources ga on ga.name=g.source_name
        and ga.source_sha256='691bc321375bb8608d9d3640a5a0f38cbd6f982c7d3b70724e67817d33825cb6'
      join saomd.master_records r on r.source_name='event_ranking_reward' and r.collection='items'
        and r.record_key=e.record_key
      join saomd.asset_sources ra on ra.name=r.source_name
        and ra.source_sha256='192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'
      join saomd.master_records m on m.source_name='event_score_reward' and m.collection='items'
        and m.record_key=e.record_key
      join saomd.asset_sources ma on ma.name=m.source_name
        and ma.source_sha256='245f8d91b7b5ff906183f1e1574e239487a92f33c8d7cd570221069357b5442f'
      where e.source_name='event' and e.collection='items' and e.record_key=d.event_id::text
        and e.payload->>'type'='4' and e.payload->>'is_ranking'='1' and e.payload->>'name'=d.title
        and 'en/'||(e.payload->>'banner_image')=d.banner_path and 'en/'||(e.payload->>'top_image')=d.top_path
        and jsonb_array_length(q.payload->'quest_scores')=d.battles
        and not exists (select 1 from jsonb_array_elements(q.payload->'quest_scores') s
           where (s->>'event_id',s->>'quest_difficulty') is distinct from (d.event_id::text,'2'))
        and g.payload->>'f002'='5' and g.payload->>'f004'='10'
        and jsonb_array_length(r.payload->'rewards')=d.placements
        and not exists (select 1 from jsonb_array_elements(r.payload->'rewards') b where b->>'f003' is distinct from '2')
        and jsonb_array_length(m.payload->'rewards')=2
    )
  ) then raise exception 'Guild events do not match the pinned quest, score, reward, or artwork masters'; end if;

  if exists (
    select 1 from planned_guild_ranking d join saomd.ios_content_packs p on p.id=d.id
    where (p.revision,p.kind,p.original_content_id,p.status,p.enabled,p.dependencies_verified,
           p.starts_at,p.ends_at,p.min_client_build,p.max_client_build,p.source_sha256)
      is distinct from (1::bigint,'ranking',d.event_id,'published',true,true,
           d.starts_at,d.ends_at,61104,2147483647,
           'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b')
  ) then raise exception 'A different revision of a requested Guild Ranking pack already exists'; end if;

  if exists (
    select 1 from planned_guild_ranking d join saomd.ios_content_packs p
      on p.id<>d.id and p.kind in ('ranking','event') and p.enabled and p.status='published'
        and tstzrange(d.starts_at,d.ends_at,'[)') && tstzrange(p.starts_at,p.ends_at,'[)')
    where p.original_content_id=d.event_id
      or (p.kind='ranking' and p.original_content_id between 490101 and 491601 and p.original_content_id%100=1)
  ) then raise exception 'A Guild Ranking overlaps an existing event or guild window'; end if;

  if exists (
    select 1 from planned_guild_ranking d join saomd.event_rotation_art a on a.logical_path=d.banner_path
    where (a.sha256,a.byte_size) is distinct from (d.banner_sha,d.banner_bytes)
  ) then raise exception 'An original Guild Ranking banner has a conflicting pin'; end if;

  if exists (
    select 1 from planned_guild_ranking d join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(d.id,1)
    where not (
      (f.logical_path,f.sha256,f.byte_size)=(d.banner_path,d.banner_sha,d.banner_bytes)
      or (f.logical_path,f.sha256,f.byte_size)=(d.top_path,d.top_sha,d.top_bytes)
    )
  ) then raise exception 'A scheduled Guild Ranking already has different media'; end if;
end;
$guard$;

insert into saomd.event_rotation_art (logical_path,sha256,byte_size)
select banner_path,banner_sha,banner_bytes from planned_guild_ranking
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs
  (id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
   status,enabled,starts_at,ends_at,dependencies_verified)
select id,1,'ranking',event_id,'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b',
       61104,2147483647,'published',true,starts_at,ends_at,true
from planned_guild_ranking on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,sha256,byte_size)
select id,1,banner_path,banner_sha,banner_bytes from planned_guild_ranking
union all
select id,1,top_path,top_sha,top_bytes from planned_guild_ranking
on conflict (pack_id,revision,logical_path) do nothing;

set constraints all immediate;
select d.event_id,d.title,d.starts_at at time zone 'Asia/Singapore' as singapore_start,
       d.ends_at at time zone 'Asia/Singapore' as singapore_end,
       p.min_client_build,count(f.logical_path) as artwork_files
from planned_guild_ranking d join saomd.ios_content_packs p on (p.id,p.revision)=(d.id,1)
join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
group by 1,2,3,4,5 order by 3;
