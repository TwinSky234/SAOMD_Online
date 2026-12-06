const promisedSword = 1711181;
const minBuild = 61106;
const packID = 'preview-61106-promised-sword';
const equipmentMaster = '749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb';
const posterPath = 'en/images/lottery/118/11181_weapon_top_s.png';
const posterDigest = '24de591e39253934c98782c41ffa93ab2ac3353221226266526eaf3986818a12';

export async function readPromisedSwordPreview(db, clientIDs, owner, build) {
 if (!owner || !Number.isSafeInteger(build) || build < minBuild || !clientIDs.includes(promisedSword)) return null;
 const [preview] = await db`select p.original_content_id::integer as client_id,'active' as state,
    floor(extract(epoch from p.starts_at))::integer as starts_at,
    floor(extract(epoch from p.ends_at))::integer as ends_at
   from saomd.ios_content_packs p
   join saomd.ios_preview_audience a on a.pack_id=p.id and a.player_id=${owner}::uuid
   where p.id=${packID} and p.revision=1 and p.original_content_id=${promisedSword} and p.kind='scout'
    and p.source_sha256=${equipmentMaster} and p.status='published' and p.enabled and p.dependencies_verified
    and ${build}::integer between p.min_client_build and p.max_client_build
    and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
    and not exists (select 1 from saomd.ios_content_packs n where n.id=p.id and n.revision>p.revision)
    and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision)
     and f.logical_path=${posterPath} and f.sha256=${posterDigest} and f.byte_size=223433)
   for share of p,a`;
 return preview??null;
}
