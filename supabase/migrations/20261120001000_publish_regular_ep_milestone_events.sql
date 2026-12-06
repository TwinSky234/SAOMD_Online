create temporary table continued_event_rotation on commit drop as
select * from jsonb_to_recordset($restored$[{"id":"event-410401-20261214","event_id":410401,"title":"Eternal Bond - The Story of the Stars","kind":"event","starts_at":"2026-12-14T00:00:00Z","ends_at":"2026-12-21T00:00:00Z","source_sha256":"99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873","min_build":61102,"art_path":"en/images/event/4104/4104_banner.png","art_sha256":"921a5c3c21049bbefa212bd7e02ddd3ba3ba6f839d639abf7c97023bbd0716d4","art_bytes":91225,"art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/921a5c3c21049bbefa212bd7e02ddd3ba3ba6f839d639abf7c97023bbd0716d4/4104_banner.png","files":[{"path":"en/images/event/4104/4104_banner.png","bytes":91225,"sha256":"921a5c3c21049bbefa212bd7e02ddd3ba3ba6f839d639abf7c97023bbd0716d4"},{"path":"en/images/event/4104/4104_top.png","bytes":141967,"sha256":"d261f4dbf9cc508ab889911ed47ca6c7f0ea931d46433bfb4fd0c601ecf519dd"},{"path":"en/images/event/4104/event_item_4104.png","bytes":22587,"sha256":"55cc7dcc253e9896908d479f4048943599d4348512da0b6cb423796a8c7bc77d"}],"has_story":true,"scout":"countdown-ticket-scout-2-event-410401"},{"id":"event-415001-20261221","event_id":415001,"title":"Journey of the Dreamer Swordsman and Wizard","kind":"event","starts_at":"2026-12-21T00:00:00Z","ends_at":"2026-12-28T00:00:00Z","source_sha256":"99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873","min_build":61102,"art_path":"en/images/event/4150/4150_banner.png","art_sha256":"7d5952966e5e399dea8ae559d587afa930158dbbc4198cfd84fc02cd939e5d9e","art_bytes":83322,"art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/7d5952966e5e399dea8ae559d587afa930158dbbc4198cfd84fc02cd939e5d9e/4150_banner.png","files":[{"path":"en/images/event/4150/4150_banner.png","bytes":83322,"sha256":"7d5952966e5e399dea8ae559d587afa930158dbbc4198cfd84fc02cd939e5d9e"},{"path":"en/images/event/4150/4150_top.png","bytes":83322,"sha256":"7d5952966e5e399dea8ae559d587afa930158dbbc4198cfd84fc02cd939e5d9e"},{"path":"en/images/event/story/event_item_story.png","bytes":21668,"sha256":"543d2c2fda7b793139caa008744fa4f9b7a5d64d9080922cd0714650c35a98da"}],"has_story":true,"scout":"countdown-ticket-scout-3"},{"id":"event-422601-20261210","event_id":422601,"title":"The Skull Reaper Attacks","kind":"event","starts_at":"2026-12-10T00:00:00Z","ends_at":"2026-12-17T00:00:00Z","source_sha256":"99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873","min_build":61102,"art_path":"en/images/event/4226/4226_banner.png","art_sha256":"5ec9be2c885162b45f49a28617ec305613f7f437e5cf7638bf69c6fe52610e3c","art_bytes":74779,"art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/5ec9be2c885162b45f49a28617ec305613f7f437e5cf7638bf69c6fe52610e3c/4226_banner.png","files":[{"path":"en/images/event/4226/4226_banner.png","bytes":74779,"sha256":"5ec9be2c885162b45f49a28617ec305613f7f437e5cf7638bf69c6fe52610e3c"},{"path":"en/images/event/4226/4226_top.png","bytes":74779,"sha256":"5ec9be2c885162b45f49a28617ec305613f7f437e5cf7638bf69c6fe52610e3c"},{"path":"en/images/event/story/event_item_story.png","bytes":21668,"sha256":"543d2c2fda7b793139caa008744fa4f9b7a5d64d9080922cd0714650c35a98da"}],"has_story":false,"scout":null},{"id":"event-423901-20261217","event_id":423901,"title":"Aincrad 100th Floor \"Ruby Palace\" -Conclusion-","kind":"event","starts_at":"2026-12-17T00:00:00Z","ends_at":"2026-12-24T00:00:00Z","source_sha256":"99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873","min_build":61102,"art_path":"en/images/event/4239/4239_banner.png","art_sha256":"af0be9bd763e41709cf97139cbd2a2860a3bf5107841bdcd38fc7ffb21d3ef13","art_bytes":81333,"art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/af0be9bd763e41709cf97139cbd2a2860a3bf5107841bdcd38fc7ffb21d3ef13/4239_banner.png","files":[{"path":"en/images/event/4239/4239_banner.png","bytes":81333,"sha256":"af0be9bd763e41709cf97139cbd2a2860a3bf5107841bdcd38fc7ffb21d3ef13"},{"path":"en/images/event/4239/4239_top.png","bytes":81333,"sha256":"af0be9bd763e41709cf97139cbd2a2860a3bf5107841bdcd38fc7ffb21d3ef13"},{"path":"en/images/common/event_point.png","bytes":10149,"sha256":"b30680bffc5d8e61bf9a080d85f950215e0c7e3a5714202540715208ff43b0c4"}],"has_story":false,"scout":null}]$restored$::jsonb)
as event (
  id text, event_id bigint, title text, kind text, starts_at timestamptz, ends_at timestamptz,
  source_sha256 text, min_build integer, art_path text, art_sha256 text, art_bytes bigint,
  art_url text, files jsonb, has_story boolean, scout text
);

do $guard$
begin
  if exists (
    select 1 from continued_event_rotation d
    join saomd.ios_content_packs p on p.original_content_id=d.event_id and p.id<>d.id
    where p.kind in ('event','ranking') and p.enabled and p.status='published'
    and tstzrange(d.starts_at,d.ends_at,'[)') && tstzrange(p.starts_at,p.ends_at,'[)')
  ) then raise exception 'Recovered event overlaps an existing release'; end if;
end;
$guard$;

insert into saomd.event_rotation_art(logical_path,sha256,byte_size)
select distinct art_path,art_sha256,art_bytes from continued_event_rotation
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,
  min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select id,1,kind,event_id,source_sha256,min_build,2147483647,'published',true,starts_at,ends_at,true
from continued_event_rotation
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select d.id,1,f.path,f.bytes,f.sha256 from continued_event_rotation d
cross join lateral jsonb_to_recordset(d.files) as f(path text,bytes bigint,sha256 text)
on conflict (pack_id,revision,logical_path) do nothing;

lock table saomd.notices in share row exclusive mode;
select setval('saomd.notices_id_seq', greatest(
  (select coalesce(max(id),1) from saomd.notices),
  (select last_value from saomd.notices_id_seq)
));
insert into saomd.notices(rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
select id,left(title,160),
  case
    when kind='ranking' then 'Find the ranking event and its difficulties in Extra Quest. Final placement rewards are sent to the Gift Box.'
    when has_story then 'Earn EP to unlock episodes in Extra Quest and replay them in the Story Event Archive.'
    else 'Find this limited-time event under Extra Quest.'
  end, 'event',starts_at,ends_at,true,art_url from continued_event_rotation
on conflict (rotation_key) do nothing;


-- Ticket Scouts stay tied to the exact original event window that awards the tickets.
insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,
  min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies,dependencies_verified)
select scout,1,'scout',event_id,source_sha256,min_build,2147483647,'published',true,starts_at,ends_at,
  array[id],true from continued_event_rotation where scout is not null
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select scout,1,art_path,art_bytes,art_sha256 from continued_event_rotation where scout is not null
on conflict (pack_id,revision,logical_path) do nothing;

set constraints all immediate;
