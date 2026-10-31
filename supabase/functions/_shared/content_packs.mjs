// Public content metadata only. Never reads or changes player/account state.
// Asset presence is NOT evidence that an event is available or a quest cleared.
const permanent=new Set(['core','tutorial','main','extra']);
const seasonal=new Set(['event','scout','ranking','exchange']);
const id=x=>typeof x==='string'&&/^[a-z0-9][a-z0-9_-]{0,95}$/.test(x);
const need=(ok,message)=>{if(!ok)throw Error(message);};
const instant=x=>typeof x==='string'&&/(Z|[+-]\d{2}:\d{2})$/.test(x)&&Number.isFinite(Date.parse(x));
const path=x=>typeof x==='string'&&x.startsWith('en/')&&x.length<=1024&&
 /^[A-Za-z0-9_./-]+$/.test(x)&&x.split('/').every(p=>p&&p!=='.'&&p!=='..');
const sha=x=>typeof x==='string'&&/^[a-f0-9]{64}$/.test(x);

export function contentPlan(packs,serverTime,build){
 need(Array.isArray(packs)&&packs.length<=4096&&instant(serverTime),'Invalid content snapshot');
 need(Number.isSafeInteger(build)&&build>0,'Invalid client build');
 const now=Date.parse(serverTime),all=new Map(),paths=new Map(),active=new Set(),blocked=new Map();
 let next=null;
 for(const p of packs){
  need(p&&id(p.id)&&!all.has(p.id)&&typeof p.enabled==='boolean'&&
   (permanent.has(p.kind)||seasonal.has(p.kind))&&Number.isSafeInteger(p.revision)&&p.revision>0&&
   Number.isSafeInteger(p.min_client_build)&&p.min_client_build>0&&
   Number.isSafeInteger(p.max_client_build)&&p.max_client_build>=p.min_client_build&&
   sha(p.source_sha256)&&typeof p.dependencies_verified==='boolean'&&
   Array.isArray(p.dependencies)&&new Set(p.dependencies).size===p.dependencies.length&&p.dependencies.every(id)&&
   Array.isArray(p.files)&&p.files.length<=60000,'Invalid content pack');
  if(permanent.has(p.kind))need(p.starts_at===null&&p.ends_at===null,'Permanent content cannot have event dates');
  else need(instant(p.starts_at)&&instant(p.ends_at)&&Date.parse(p.starts_at)<Date.parse(p.ends_at),'Dated content requires a valid window');
  need(p.files.length>0||!p.dependencies_verified,'Verified pack has no resources');
  const local=new Set();
  for(const f of p.files){
   need(f&&Object.keys(f).sort().join(',')==='bytes,path,sha256'&&path(f.path)&&!local.has(f.path)&&sha(f.sha256)&&Number.isSafeInteger(f.bytes)&&f.bytes>0&&f.bytes<=536870912,'Invalid content file');
   local.add(f.path);
  }
  all.set(p.id,p);
  need(all.size<=4096,'Content pack limit exceeded');
  const supported=build>=p.min_client_build&&build<=p.max_client_build;
  if(p.enabled&&supported){
   if(permanent.has(p.kind)||Date.parse(p.starts_at)<=now&&now<Date.parse(p.ends_at))active.add(p.id);
   if(seasonal.has(p.kind))for(const t of [Date.parse(p.starts_at),Date.parse(p.ends_at)])if(t>now&&(next===null||t<next))next=t;
  }
 }
 const visiting=new Set(),ready=new Set();
 function resolve(key){
  if(ready.has(key))return true;
  if(!active.has(key)){blocked.set(key,'unavailable-dependency');return false;}
  if(visiting.has(key)){blocked.set(key,'dependency-cycle');return false;}
  const p=all.get(key);
  if(!p.dependencies_verified){blocked.set(key,'unverified-dependencies');return false;}
  visiting.add(key);let ok=true;
  for(const dep of p.dependencies)if(!resolve(dep))ok=false;
  visiting.delete(key);
  if(ok)ready.add(key);else if(!blocked.has(key))blocked.set(key,'unavailable-dependency');
  return ok;
 }
 for(const key of [...active].sort())resolve(key);
 // Conflicting active versions are a release error; never choose one at random.
 const selected=[...ready].sort().map(key=>all.get(key));
 for(const p of selected)for(const f of p.files){
  const previous=paths.get(f.path);
  need(!previous||previous.sha256===f.sha256&&previous.bytes===f.bytes,'Conflicting active resource versions');
  if(previous)previous.packs.push(p.id);else paths.set(f.path,{path:f.path,sha256:f.sha256,bytes:f.bytes,packs:[p.id]});
  need(paths.size<=60000,'Content file limit exceeded');
 }
 const files=[...paths.values()].sort((a,b)=>a.path.localeCompare(b.path));
 const total=files.reduce((n,f)=>n+f.bytes,0);need(Number.isSafeInteger(total),'Resource size overflow');
 return {schema:1,scope:'scheduled-ios-content',server_time:new Date(now).toISOString(),
  next_change_at:next===null?null:new Date(next).toISOString(),
  packs:selected.map(p=>({id:p.id,kind:p.kind,revision:p.revision,source_sha256:p.source_sha256,starts_at:p.starts_at,ends_at:p.ends_at})),
  files,total_bytes:total,blocked:[...blocked].sort().map(([id,reason])=>({id,reason})),
  // This is a selection plan, not permission to erase an existing game cache.
  cache_deletion_authorized:false};
}

export function missingContent(plan,verifiedCache){
 need(plan?.schema===1&&plan.scope==='scheduled-ios-content'&&Array.isArray(plan.files)&&
  Array.isArray(verifiedCache),'Invalid download inputs');
 const cache=new Map();
 for(const f of verifiedCache){need(f&&path(f.path)&&sha(f.sha256)&&Number.isSafeInteger(f.bytes)&&f.bytes>0&&!cache.has(f.path),'Invalid verified cache');cache.set(f.path,f);}
 const files=plan.files.filter(f=>{const c=cache.get(f.path);return !c||c.sha256!==f.sha256||c.bytes!==f.bytes;});
 return {files,total_bytes:files.reduce((n,f)=>n+f.bytes,0)};
}
