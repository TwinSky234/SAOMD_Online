export const firstShopCrystalBuild = 61114;
export const shopCrystalRewardHash = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
const itemMasterHash = '8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9';

export async function readShopCrystalPack(tx, build, packID, eventID, campaign) {
 if (!campaign || build < firstShopCrystalBuild || packID !== campaign.packID || eventID !== campaign.anchor) return null;
 const {anchor, currency, name, path, sha256, bytes} = campaign;
 const key = path.split('/').at(-1);
 const [pack] = await tx`select p.revision, p.starts_at, p.ends_at
  from saomd.ios_content_packs p
  join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
   and (f.logical_path,f.sha256,f.byte_size)=(${'en/images/lottery/'+path},${sha256},${bytes})
  join saomd.scout_archive_urls a on (a.archive_path,a.sha256,a.byte_size)=(${path},${sha256},${bytes})
  where p.id=${packID} and p.original_content_id=${anchor} and p.kind='scout'
   and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
   and p.status='published' and p.enabled and p.dependencies_verified and cardinality(p.dependencies)=0
   and p.source_sha256=${shopCrystalRewardHash}
   and ${build} between p.min_client_build and p.max_client_build
   and p.starts_at<=statement_timestamp() and statement_timestamp()<p.ends_at
   and exists (select 1 from saomd.master_records m join saomd.asset_sources s
    on s.name=m.source_name and s.source_sha256=${shopCrystalRewardHash}
    where m.source_name='reward_content' and m.collection='items' and m.payload->>'group_id'=${String(anchor)}
      and (m.payload->'contents') @> jsonb_build_array(jsonb_build_object('reward_type',1,'reward_id',${currency}::integer,'amount',10)))
   and exists (select 1 from saomd.master_records m join saomd.asset_sources s
    on s.name=m.source_name and s.source_sha256=${itemMasterHash}
    where m.source_name='item' and m.collection='items'
      and m.payload @> jsonb_build_object('master_item_id',${currency}::integer,'item_type',26,'name',${name}::text))
   and not exists (select 1 from saomd.scout_archive_urls a
    where regexp_replace(a.archive_path,'^.*/','')=${key} and (a.sha256,a.byte_size) is distinct from (${sha256},${bytes}))
   and not exists (select 1 from saomd.content_assets a
    where a.path=${'banner-preview/'+key} and a.active and a.mime_type='image/png' and a.data is not null
     and (a.sha256,a.size_bytes) is distinct from (${sha256},${bytes}))
  for share of p`;
 return pack ?? null;
}
