import {stepPlan, slotPool, quote, sideOptions} from "./step_up.mjs";
import {normalPlan, normalRules} from "./historical_rules.mjs";
import postgres from "postgres";
import {ownedProfileFromRows, mayMergeOfflineRoster} from "./owned_profile_contract.mjs";
import {validatePartyChange, validateFavoriteChange, requireOwnedMasters} from "./formation_contract.mjs";
import {DEFAULT_ID,defaultScoutCatalogFromRows,scheduledScoutCatalogFromRows,composeLiveScoutMenu,STEP_UP_PILOT_ID,registeredStepUpCatalogFromRows} from "./scout_live_catalog_contract.mjs";
import {computeStoryProgress,validateStoryClearRequest,validateStoryMasterRequest,validateMainStoryClear} from "./story_progression.mjs";
import {validateTownPresenceInput} from "./town_presence_contract.mjs";
import {validateProfileName,profileNameDecision} from "./profile_name_contract.mjs";
import {GuildError, guildDirectory, guildHome, createGuild, joinGuild, decideGuildRequest, leaveGuild, changeGuildRole, editGuild, removeGuildMember, guildChat, postGuildChat} from "./guild_repository.mjs";
import {SocialError, friendProfiles, updateFollow, supporterProfiles, followNotifications, markFollowNotificationsRead} from "./social_repository.mjs";
import {nativeSocial} from "./native_social.mjs";
import {DeviceTransferError, issueDeviceTransfer, previewDeviceTransfer, completeDeviceTransfer} from "./device_transfer.mjs";
import {recordGuildLogin} from "./guild_missions.mjs";
import {queueClosedCastleRewards} from "../_shared/guild_castles.mjs";
import {rankCost} from "../saomd-rank/reconstructed_rank.mjs";
import {entryDecision,readEntryPolicy} from "../_shared/entry_policy.mjs";
const sql=postgres(Deno.env.get("SUPABASE_DB_URL")!,{prepare:false,max:1,idle_timeout:10,connect_timeout:10,max_lifetime:60,types:{bigint:{to:20,from:[20],serialize:String,parse:(x:string)=>{const n=Number(x);if(!Number.isSafeInteger(n))throw Error("Integer exceeds JSON range");return n;}}}});
class ApiError extends Error { constructor(public status:number,message:string){super(message);} }
const response=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
const androidTransferEnabled=Deno.env.get("SAOMD_ANDROID_TRANSFER_ENABLED")==="1";
function fail(status:number,message:string):never{throw new ApiError(status,message);}
const str=(v:unknown,name:string,min=1,max=100):string=>typeof v==="string"&&v.length>=min&&v.length<=max?v:fail(422,`Invalid ${name}`);
const integer=(v:unknown,name:string,min:number,max:number):number=>typeof v==="number"&&Number.isSafeInteger(v)&&v>=min&&v<=max?v:fail(422,`Invalid ${name}`);
const uuid=(v:string)=>/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v)?v:fail(422,"Invalid ID");
const key=(v:unknown)=>{const k=str(v,"request_key",8,100);return /^[A-Za-z0-9_-]+$/.test(k)?k:fail(422,"Invalid request_key");};
function fields(body:Record<string,unknown>,allowed:string[]){if(Object.keys(body).some(k=>!allowed.includes(k)))fail(422,"Unknown request fields");}
async function body(req:Request,maxSize=8192){
 const reader=req.body?.getReader();if(!reader)fail(422,"Missing request body");
 let size=0;const chunks:Uint8Array[]=[];
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>maxSize){await reader.cancel();fail(413,"Request too large");}chunks.push(value);}
 const data=new Uint8Array(size);let offset=0;for(const c of chunks){data.set(c,offset);offset+=c.length;}
 try{const value=JSON.parse(new TextDecoder().decode(data));if(value===null||typeof value!=="object"||Array.isArray(value))fail(422,"Object required");return value as Record<string,unknown>;}catch(e){if(e instanceof ApiError)throw e;return fail(422,"Invalid JSON");}
}
async function digest(token:string){return Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(token)))).map(x=>x.toString(16).padStart(2,"0")).join("");}
function page(url:URL,max=100,defaultLimit=50){
 const parse=(name:string,fallback:number,cap:number)=>{const v=url.searchParams.get(name);if(v===null)return fallback;if(!/^\d+$/.test(v))fail(422,`Invalid ${name}`);return integer(Number(v),name,name==="limit"?1:0,cap);};
 return {limit:parse("limit",defaultLimit,max),offset:parse("offset",0,1_000_000)};
}
function pick(pool:postgres.Row[]){
 const total=pool.reduce((n,r)=>n+Number(r.weight),0);if(!Number.isSafeInteger(total)||total<=0)fail(409,"Invalid pool");
 const bound=BigInt(total),range=1n<<64n,cap=range-range%bound;let n:bigint;
 do{n=crypto.getRandomValues(new BigUint64Array(1))[0];}while(n>=cap);
 let ticket=Number(n%bound);for(const r of pool){ticket-=Number(r.weight);if(ticket<0)return r;}return fail(500,"Draw failed");
}
function planStep(rules:unknown, completed:number, pool:postgres.Row[]) {
 try { return stepPlan(rules,completed,pool); }
 catch { return fail(409,"Incomplete or invalid step-up configuration; draw disabled"); }
}
async function registeredStepUpRecord(db: any, user: string, fallback: any) {
 const [source]=await db`select b.*,21181 as pilot_source_id from saomd.banners b where b.id=${STEP_UP_PILOT_ID}
  and b.active and b.registered_live_draw_enabled and b.starts_at<=now() and b.ends_at>now()
  and exists (select 1 from saomd.content_assets a where a.path='banner-preview/21181_scout_top_s.png'
    and a.active and a.data is not null) for share of b`;
 if(!source)return null;
 const pool=await db`select p.character_id,p.weight,c.rarity,c.name,c.attribute
  from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
  where p.banner_id=${source.id} order by p.character_id for share of p`;
 const [{n}]=await db`select count(*) as n from saomd.draws where player_id=${user} and banner_id=${DEFAULT_ID}
  and response->>'scheduled_source_banner_id'=${source.id} and response ? 'step_up'`;
 try {
  const bundle=registeredStepUpCatalogFromRows(fallback,source,pool,Number(n));
  return {source,pool,bundle,digest:await digest(JSON.stringify(bundle.canonical))};
 }catch{return null;}
}
// Town promotions follow the same banner windows and account eligibility as Scout.
async function scheduledTownPromos(db:any, user:string) {
 return db`select b.id,b.name,p.source_target_id as historical_source_id,
   p.master_banner_id,p.image_file,p.action_kind,
   floor(extract(epoch from b.starts_at))::integer as starts_at_epoch,
   floor(extract(epoch from b.ends_at))::integer as ends_at_epoch,
   ('banner-preview/'||p.image_file) as manifest_path,1 as manifest_revision
  from saomd.banners b
  join saomd.town_promo_catalog p
   on p.source_target_id=case when b.id=${STEP_UP_PILOT_ID} then 21181 else b.historical_source_id end
  join saomd.registered_scout_rollout gate on gate.player_id=${user} and gate.enabled
  where b.active and b.registered_live_draw_enabled and b.starts_at<=now() and b.ends_at>now()
    and (exists (select 1 from saomd.scout_archive_urls a
          where a.archive_path=replace(p.image_path,'images/lottery/','') and a.byte_size between 1 and 4194304)
       or exists (select 1 from saomd.content_assets a where a.path='banner-preview/'||p.image_file
          and a.active and a.mime_type='image/png' and a.data is not null and a.size_bytes between 1 and 4194304))
    and ((b.provenance in ('historical_verified','personal_standard_fallback') and b.draw_options is not null and b.step_rules is null)
       or (b.id=${STEP_UP_PILOT_ID} and gate.max_count=11 and b.step_rules is not null))
  order by b.starts_at desc,b.id limit 13`;
}
function sameRuleRequest(a:any,b:any){
 if(a==null||b==null)return a==null&&b==null;
 return (a.sequence??null)===(b.sequence??null)&&a.revision===b.revision&&a.cost===b.cost;
}
function duplicateReward(row:any){
 const rarity=Number(row.rarity);
 if(rarity===2)return {item_id:2003,amount:1};
 if(rarity===3)return {item_id:2003,amount:2};
 if(rarity===4)return {item_id:2003,amount:50};
 if(rarity===5)return {item_id:2003,amount:100};
 if(rarity===6){
  const item={1:2501,2:2502,3:2503,4:2504,5:2505,6:2506,7:2507}[Number(row.attribute) as 1|2|3|4|5|6|7];
  if(!item)fail(409,"Six-star character has no supported elemental duplicate reward");
  return {item_id:item,amount:100};
 }
 return null;
}
Deno.serve(async req=>{
 try{
  const url=new URL(req.url),path=url.pathname.split("/saomd-api").pop()||"/",method=req.method;
  if(path==="/health"&&method==="GET"){await sql`select 1 from saomd.players limit 1`;return response({status:"ok",client_protocol:"custom-v1",runtime:"supabase-edge"});}
  const entry = entryDecision(req.headers, await readEntryPolicy(sql,Deno.env.get("SAOMD_ENTRY_POLICY")));
  if (entry.status !== 200) return response(entry, entry.status);
  if(method==="POST"&&path==="/v1/device-transfer/preview"){
   const request=await body(req,2048);
   if(request.platform==="android"&&!androidTransferEnabled)fail(409,"Android Data Transfer is not available in this build.");
   return response(await previewDeviceTransfer(sql,request));
  }
  if(method==="POST"&&path==="/v1/device-transfer/complete")
   return response(await completeDeviceTransfer(sql,await body(req,1024)));
  const authorization=req.headers.get("Authorization")??"";
  if(!authorization.startsWith("Bearer "))fail(401,"Bearer token required");
  const token=authorization.slice(7);if(token.length<32||token.length>256)fail(401,"Invalid token");
  const credentialHash=await digest(token);
  const users=await sql`select id,player_code from saomd.players where token_sha256=${credentialHash}`;
  if(!users.length)fail(401,"Invalid token");const user=users[0].id;
  if(method==="POST"&&path==="/v1/device-transfer/issue"){
   const request=await body(req,2*1024*1024+1024);
   if(request.platform==="android"&&!androidTransferEnabled)fail(409,"Android Data Transfer is not available in this build.");
   return response(await issueDeviceTransfer(sql,user,credentialHash,request));
  }
  if(method==="GET"&&path==="/v1/me")return response((await sql`select id,display_name,diamonds,created_at from saomd.players where id=${user}`)[0]);
  if(method==="POST"&&path==="/v1/profile/name"){
   let change;try{change=validateProfileName(await body(req));}catch{return fail(422,"Invalid name request");}
   const result=await sql.begin(async tx=>{
    // Ownership comes ONLY from the authenticated token, never request JSON.
    const rows=await tx`select id,player_code,display_name,profile_comment from saomd.players where id=${user} for update`;
    if(rows.length!==1||!rows[0].player_code)fail(409,"Registered account required");
    let decision;try{decision=profileNameDecision(rows[0].display_name,change,rows[0].profile_comment);}catch{return fail(409,"Player profile changed");}
    const edit=change.profileComment!==undefined;
    if(decision==="update")await tx`update saomd.players
      set display_name=${change.displayName},profile_comment=${edit?change.profileComment:rows[0].profile_comment} where id=${user}`;
    return {version:1,build:555,scope:"registered-profile-name",player_id:user,display_name:change.displayName,confirmed:true,
      ...(edit?{profile_comment:change.profileComment}:{})};
   });return response(result);
  }
  if(method==="POST"&&path==="/v1/profile/title"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const request=await body(req);
   fields(request,["protocol","build","title_id"]);
   integer(request.protocol,"protocol",1,1);
   integer(request.build,"build",555,555);
   const title=integer(request.title_id,"title",0,2147483647);
   const result=await sql.begin(async tx=>{
    const registered=await tx`select id from saomd.players where id=${user} and player_code is not null for update`;
    if(registered.length!==1)fail(409,"Registered account required");
    if(title){
     const earned=await tx`select title_id from saomd.player_titles where player_id=${user} and title_id=${title} for key share`;
     if(!earned.length)fail(422,"Title must be earned by this player");
    }
    const saved=await tx`update saomd.player_profile set display_title_id=${title||null}, display_title_set_at=now() where player_id=${user}
      returning coalesce(display_title_id,0) as title_id`;
    if(saved.length!==1)fail(409,"Profile unavailable");
    return {version:1,build:555,scope:"registered-display-title",player_id:user,title_id:saved[0].title_id};
   });
   return response(result);
  }
  if(method==="GET"&&path==="/v1/player-state"){
   // One query keeps wallet and complete ownership in the same MVCC snapshot.
   const rows=await sql`select p.id as player_id,p.display_name,p.diamonds,i.character_id,i.native_id,i.copies,i.level
    from saomd.players p left join saomd.inventory i on i.player_id=p.id where p.id=${user} order by i.native_id`;
   if(!rows.length)fail(404,"Player not found");const first=rows[0];
   return response({version:1,scope:"wallet-and-characters",complete:true,
    player:{id:first.player_id,display_name:first.display_name,diamonds:first.diamonds},
    inventory:rows.filter(r=>r.native_id!==null).map(r=>({character_id:r.character_id,native_id:r.native_id,copies:r.copies,level:r.level}))});
  }
  if(path==="/v1/social/native"&&method==="POST"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const request=await body(req,4096);
   fields(request,["action","input"]);
   const action=str(request.action,"Social action",1,32);
   if(!request.input||Array.isArray(request.input)||typeof request.input!=="object")fail(422,"Invalid social input");
   return response({player_id:user,action,native:await nativeSocial(sql,user,action,request.input)});
  }
  if(path.startsWith("/v1/social/")){
   if(!users[0].player_code)fail(409,"Registered account required");
   const {limit,offset}=page(url,50,30);
   if(path==="/v1/social/friends"&&method==="GET"){
    const view=url.searchParams.get("view")??"friends";
    if(!["friends","following","followers","search"].includes(view))fail(422,"Invalid Friends view");
    const nativeId=view==="search"?integer(Number(url.searchParams.get("id")),"player ID",100000000,2147483647):0;
    return response({players:await friendProfiles(sql,user,view,nativeId,limit,offset)});
   }
   if(path==="/v1/social/follow"&&method==="POST"){
    const request=await body(req,1024);
    fields(request,["native_user_id","follow"]);
    const nativeId=integer(request.native_user_id,"player ID",100000000,2147483647);
    if(typeof request.follow!=="boolean")fail(422,"Invalid Follow action");
    return response(await updateFollow(sql,user,nativeId,request.follow));
   }
   if(path==="/v1/social/supporters"&&method==="GET")
    return response({supporters:await supporterProfiles(sql,user,limit,offset)});
   if(path==="/v1/social/notifications"&&method==="GET")
    return response({notifications:await followNotifications(sql,user,limit,offset)});
   if(path==="/v1/social/notifications"&&method==="POST"){
    const request=await body(req,2048);
    fields(request,["ids"]);
    if(!Array.isArray(request.ids)||request.ids.length>50)fail(422,"Invalid notification IDs");
    return response(await markFollowNotificationsRead(sql,user,request.ids.map(id=>integer(id,"notification ID",1,Number.MAX_SAFE_INTEGER))));
   }
  }
  if(path==="/v1/guild"&&method==="GET"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const query=url.searchParams.get("name")??"";
   if([...query].length>10||/[\p{Cc}\p{Cs}]/u.test(query))fail(422,"Invalid Guild search");
   return response(await guildDirectory(sql,user,query));
  }
  if(path==="/v1/guild/home"&&method==="GET"){
   if(!users[0].player_code)fail(409,"Registered account required");
   return response(await guildHome(sql,user));
  }
  if(path==="/v1/guild/chat"){
   if(!users[0].player_code)fail(409,"Registered account required");
   if(method==="GET"){
    const {limit}=page(url,50,30);
    const cursor=url.searchParams.get("before");
    const before=cursor===null?null:integer(Number(cursor),"Guild chat cursor",1,Number.MAX_SAFE_INTEGER);
    return response({messages:await guildChat(sql,user,limit,before)});
   }
   if(method==="POST"){
    const request=await body(req,2048);
    fields(request,["request_key","message"]);
    const message=str(request.message,"Guild chat message",1,256).trim();
    if(!message||/[\p{Cc}\p{Cs}]/u.test(message))fail(422,"Invalid Guild chat message");
    return response({message:await postGuildChat(sql,user,key(request.request_key),message)});
   }
  }
  if(path==="/v1/guild"&&method==="POST"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const request=await body(req,2048);
   const guildId=()=>integer(request.guild_id,"Guild ID",1,Number.MAX_SAFE_INTEGER);
   const playerByNativeId=async()=>{
    const uid=integer(request.native_user_id,"player ID",100000000,2147483647);
    const [other]=await sql`select player_id from saomd.multiplayer_identities where native_user_id=${uid}`;
    if(!other)fail(404,"Player unavailable");
    return other.player_id;
   };
   switch(request.action){
    case "create": {
     fields(request,["action","name","icon_id","mood","requires_approval"]);
     const name=str(request.name,"Guild name",1,20).trim();
     if(!name||[...name].length>10||/[\p{Cc}\p{Cs}]/u.test(name)||typeof request.requires_approval!=="boolean")
      fail(422,"Invalid Guild details");
     return response(await createGuild(sql,user,{name,icon_id:integer(request.icon_id,"Guild icon",1,3),
      mood:integer(request.mood,"Guild mood",0,255),requires_approval:request.requires_approval}));
    }
    case "join":
     fields(request,["action","guild_id"]);
     return response(await joinGuild(sql,user,guildId()));
    case "edit": {
     fields(request,["action","guild_id","name","icon_id","mood","requires_approval","board"]);
     const name=request.name===undefined?undefined:str(request.name,"Guild name",1,20).trim();
     if(name!==undefined&&(!name||[...name].length>10||/[\p{Cc}\p{Cs}]/u.test(name)))
      fail(422,"Invalid Guild name");
     if(request.requires_approval!==undefined&&typeof request.requires_approval!=="boolean")
      fail(422,"Invalid Guild approval rule");
     const board=request.board===undefined?undefined:str(request.board,"Guild notice",0,256);
     if(board?.includes("\0"))fail(422,"Invalid Guild notice");
     return response(await editGuild(sql,user,guildId(),{name,board,
      icon_id:request.icon_id===undefined?undefined:integer(request.icon_id,"Guild icon",1,3),
      mood:request.mood===undefined?undefined:integer(request.mood,"Guild mood",0,255),
      requires_approval:request.requires_approval}));
    }
    case "remove":
     fields(request,["action","guild_id","native_user_id"]);
     return response(await removeGuildMember(sql,user,await playerByNativeId(),guildId()));
    case "approve":
    case "deny":
     fields(request,["action","guild_id","native_user_id"]);
     return response(await decideGuildRequest(sql,user,await playerByNativeId(),guildId(),request.action==="approve"));
    case "leave":
     fields(request,["action"]);
     return response(await leaveGuild(sql,user));
    case "role":
     fields(request,["action","guild_id","native_user_id","role"]);
     if(!["commander","vice_commander","member"].some(role=>role===request.role))fail(422,"Invalid Guild role");
     return response(await changeGuildRole(sql,user,await playerByNativeId(),guildId(),request.role));
    default: return fail(422,"Invalid Guild action");
   }
  }
  if(method==="GET"&&path==="/v1/owned-profile"){
   // A single SELECT observes the complete owned roster, current rank, and
   // party together; native offline DummyDriver members are never included.
   if(!users[0].player_code)fail(409,"Registered account required");
   const rows=await sql`select p.id as player_id,p.player_code,p.display_name,p.profile_comment,p.diamonds,
       progress.player_rank,progress.rank_exp,profile.favorite_character_id,
       case when profile.display_title_set_at is not null then coalesce(profile.display_title_id,0) end as display_title_id,
       formation.revision as formation_revision,coalesce(guild.guild_id,0) as guild_id,
       wallet.gold as saved_gold,rank_state.exp_into_rank,
       i.character_id,i.native_id,i.level,i.copies,
       c.name as character_name,c.rarity,c.sprite_image,party.slot as party_slot
     from saomd.players p
     join saomd.player_progress progress on progress.player_id=p.id
     join saomd.player_profile profile on profile.player_id=p.id
     join saomd.player_formation_revisions formation on formation.player_id=p.id
     left join saomd.guild_members guild on guild.player_id=p.id
     left join saomd.gameplay_wallets wallet on wallet.player_id=p.id
     left join saomd.player_rank_policy rank_state on rank_state.player_id=p.id
       and rank_state.player_rank=progress.player_rank
       and rank_state.legacy_rank_exp+rank_state.total_new_exp=progress.rank_exp
     left join saomd.inventory i on i.player_id=p.id
     left join saomd.characters c on c.id=i.character_id
     left join saomd.player_party_slots party
       on party.player_id=p.id and party.character_id=i.character_id
     where p.id=${user} order by i.native_id`;
   let owned;
   try { owned=ownedProfileFromRows(rows); }
   catch { return fail(409,"Registered owned profile is incomplete"); }
   if(url.searchParams.get("recover_social")!=="1")return response(owned);
   const first=rows[0];
   const recovery:Record<string,number>={guild_id:first.guild_id};
   if(Number.isSafeInteger(first.saved_gold)&&first.saved_gold>=0)recovery.gold=first.saved_gold;
   if(url.searchParams.get("recover_guild_wallet")==="1"&&Number.isSafeInteger(first.saved_gold)){
    const [investment]=await sql`select receipt.gold_before from saomd.guild_investment_receipts receipt
      join saomd.gameplay_wallets wallet on wallet.player_id=receipt.player_id
      where receipt.player_id=${user} and receipt.recorded_at=wallet.updated_at
        and receipt.gold_after=wallet.gold and wallet.gold=${first.saved_gold} limit 1`;
    if(investment)recovery.guild_investment_gold_before=investment.gold_before;
   }
   if(url.searchParams.get("recover_guild_wallet")==="1"){
    try{await recordGuildLogin(sql,user);}catch{console.warn("Guild login progress could not be recorded");}
    try{await queueClosedCastleRewards(sql,user);}catch{console.warn("Guild castle rewards could not be queued");}
   }
   if(Number.isSafeInteger(first.exp_into_rank)&&first.exp_into_rank>=0&&first.exp_into_rank<=first.rank_exp){
    recovery.level_rank_point=first.rank_exp-first.exp_into_rank;
    recovery.necessary_rank_point=recovery.level_rank_point+(rankCost(first.player_rank)??0);
   }
   return response({...owned,profile_recovery:recovery});
  }
  if(method==="PUT"&&path==="/v1/party"){
   if(!users[0].player_code)fail(409,"Registered account required");
   let change;
   try { change=validatePartyChange(await body(req)); }
   catch(e) { return fail(422,e instanceof Error?e.message:"Invalid party"); }
   const result=await sql.begin(async tx=>{
    // Serialize formation edits with player-level row lock. Every master ID is
    // checked against this authenticated player's inventory, not DummyDriver.
    const registered=await tx`select id,player_code from saomd.players where id=${user} for update`;
    if(registered.length!==1||!registered[0].player_code)fail(409,"Registered account required");
    const revisions=await tx`select revision from saomd.player_formation_revisions where player_id=${user} for update`;
    if(revisions.length!==1)fail(409,"Formation not initialized");
    const current=Number(revisions[0].revision);
    if(current!==change.expectedRevision)fail(409,"Formation changed; reload owned-profile");
    const inventory=await tx`select character_id,native_id from saomd.inventory where player_id=${user}`;
    let owned;
    try { owned=requireOwnedMasters(change.masters,inventory); }
    catch { return fail(422,"Party characters must be owned by this player"); }
    // Replace all slots atomically. The registration trigger never executes
    // on a party edit and must never restore Kirito after he is swapped out.
    await tx`delete from saomd.player_party_slots where player_id=${user}`;
    for(const member of change.party)
     await tx`insert into saomd.player_party_slots(player_id,slot,character_id)
       values(${user},${member.slot},${member.character_id})`;
    const next=current+1;
    await tx`update saomd.player_formation_revisions
      set revision=${next},updated_at=now() where player_id=${user}`;
    return {version:1,build:555,scope:"registered-formation-write",complete:true,
      formation_revision:next,
      party:change.party.map(m=>({...m,backend_owned_id:owned.get(m.character_id)}))};
   });
   return response(result);
  }
  if(method==="PUT"&&path==="/v1/favorite"){
   if(!users[0].player_code)fail(409,"Registered account required");
   let change;
   try { change=validateFavoriteChange(await body(req)); }
   catch(e) { return fail(422,e instanceof Error?e.message:"Invalid favourite"); }
   const result=await sql.begin(async tx=>{
    const registered=await tx`select id,player_code from saomd.players where id=${user} for update`;
    if(registered.length!==1||!registered[0].player_code)fail(409,"Registered account required");
    const revisions=await tx`select revision from saomd.player_formation_revisions where player_id=${user} for update`;
    if(revisions.length!==1)fail(409,"Formation not initialized");
    const current=Number(revisions[0].revision);
    if(current!==change.expectedRevision)fail(409,"Formation changed; reload owned-profile");
    if(change.character_id!==null){
     const inventory=await tx`select character_id,native_id from saomd.inventory where player_id=${user}`;
     try { requireOwnedMasters([change.character_id],inventory); }
     catch { return fail(422,"Favourite must be owned by this player"); }
    }
    const updated=await tx`update saomd.player_profile
      set favorite_character_id=${change.character_id},updated_at=now()
      where player_id=${user} returning player_id`;
    if(updated.length!==1)fail(409,"Registered profile not initialized");
    const next=current+1;
    await tx`update saomd.player_formation_revisions
      set revision=${next},updated_at=now() where player_id=${user}`;
    return {version:1,build:555,scope:"registered-formation-write",complete:true,
      formation_revision:next,favorite_character_id:change.character_id};
   });
   return response(result);
  }
  if(method==="POST"&&path==="/v1/player-state/merge-local"){
   if(!mayMergeOfflineRoster(users[0].player_code))fail(409,"Legacy offline-roster merge is disabled for registered accounts");
   const b=await body(req,131072);fields(b,["version","build","scope","complete","count","characters"]);
   if(b.version!==1||b.build!==555||b.scope!=="client-character-identities-and-levels"||b.complete!==true)fail(422,"Invalid local inventory snapshot");
   const count=integer(b.count,"count",1,4096),raw=b.characters;
   if(!Array.isArray(raw)||raw.length!==count)fail(422,"Invalid runtime character count");
   const ids=new Set<number>(),masters=new Set<number>(),characters:{character_id:number,level:number}[]=[];
   for(const value of raw){
    if(value===null||typeof value!=="object"||Array.isArray(value))fail(422,"Invalid runtime character");
    const row=value as Record<string,unknown>;fields(row,["id","master_character_id","level"]);
    const id=integer(row.id,"id",1,2147483647),master=integer(row.master_character_id,"master_character_id",1,4294967295),level=integer(row.level,"level",1,1000);
    if(ids.has(id)||masters.has(master))fail(422,"Duplicate local owned ID or character master");
    ids.add(id);masters.add(master);characters.push({character_id:master,level});
   }
   const result=await sql.begin(async tx=>{
    await tx`select id from saomd.players where id=${user} for update`;
    const payload=tx.json(characters);
    const missing=await tx`select incoming.character_id from jsonb_to_recordset(${payload}::jsonb) as incoming(character_id bigint,level integer)
      left join saomd.characters c on c.id=incoming.character_id where c.id is null limit 1`;
    if(missing.length)fail(422,"Unknown character master in local inventory");
    const before=Number((await tx`select count(*) as n from saomd.inventory where player_id=${user}`)[0].n);
    await tx`insert into saomd.inventory(player_id,character_id,copies,level)
      select ${user},incoming.character_id,1,incoming.level
      from jsonb_to_recordset(${payload}::jsonb) as incoming(character_id bigint,level integer)
      on conflict(player_id,character_id) do update set level=greatest(saomd.inventory.level,excluded.level)`;
    const after=Number((await tx`select count(*) as n from saomd.inventory where player_id=${user}`)[0].n);
    return {version:1,scope:"server-character-baseline-merge",complete:true,capture_count:count,
      added:after-before,inventory_count:after,copies_policy:"preserve-existing-or-one",level_policy:"maximum-existing-or-local"};
   });
   return response(result);
  }
  if(method==="GET"&&path==="/v1/story/progress"){
   if(!users[0].player_code)fail(409,"Registered account required");
   // Main story only. Event world 9001 and every non-SAO/ALO/GGO world are
   // deliberately excluded from this authoritative progression ledger.
   const appearance=await sql`select
       (m.payload->>'quest_id')::bigint as quest_id,
       (m.payload->>'stage_id')::bigint as stage_id,
       (m.payload->>'required_cleared_quest')::bigint as required_cleared_quest
     from saomd.master_records m
     join saomd.quests q on q.id=(m.payload->>'quest_id')::bigint
     where m.source_name='quest_appearance' and m.collection='items'
       and q.source_name='quest' and q.world_id in (1001,1002,1003)
     order by (m.payload->>'stage_id')::bigint`;
   const cleared=await sql`select quest_id from saomd.story_quest_clears
     where player_id=${user} order by quest_id`;
   let progress;
   try{progress=computeStoryProgress(appearance,cleared.map((x:any)=>Number(x.quest_id)));}
   catch{return fail(409,"Registered main-story progression is inconsistent");}
   return response({...progress,playerId:user});
  }
  if(method==="POST"&&path==="/v1/story/clear"){
   if(!users[0].player_code)fail(409,"Registered account required");
   let clearRequest;
   try{clearRequest=validateStoryClearRequest(await body(req));}
   catch(e){return fail(422,e instanceof Error?e.message:"Invalid story clear request");}

   const result=await sql.begin(async tx=>{
    const registered=await tx`select id,player_code from saomd.players
      where id=${user} for update`;
    if(registered.length!==1||!registered[0].player_code)
     fail(409,"Registered account required");

    const appearance=await tx`select
        (m.payload->>'quest_id')::bigint as quest_id,
        (m.payload->>'stage_id')::bigint as stage_id,
        (m.payload->>'required_cleared_quest')::bigint as required_cleared_quest
      from saomd.master_records m
      join saomd.quests q on q.id=(m.payload->>'quest_id')::bigint
      where m.source_name='quest_appearance' and m.collection='items'
        and q.source_name='quest' and q.world_id in (1001,1002,1003)
      order by (m.payload->>'stage_id')::bigint`;
    const before=await tx`select quest_id from saomd.story_quest_clears
      where player_id=${user} order by quest_id`;
    const beforeIds=before.map((x:any)=>Number(x.quest_id));

    const masters=await tx`select q.id,q.world_id,q.payload->>'type' as type
      from saomd.quests q
      where q.id=${clearRequest.questId} and q.source_name='quest'
        and q.world_id in (1001,1002,1003)`;
    if(masters.length!==1)fail(409,"Quest is not in registered main story");
    const expectedKind=String(masters[0].type)==="Quest"?"battle":
      String(masters[0].type)==="Story"?"story":null;
    if(expectedKind===null||expectedKind!==clearRequest.clearKind)
      fail(409,"Clear kind does not match original quest type");

    let allowedDifficulties:number[]=[];
    if(expectedKind==="battle"){
     const levelRows=await tx`select payload from saomd.master_records
       where source_name='quest_level' and collection='items'
         and record_key=${String(clearRequest.questId)}`;
     if(levelRows.length!==1||!Array.isArray(levelRows[0].payload?.levels))
      fail(409,"Original battle difficulties unavailable");
     allowedDifficulties=levelRows[0].payload.levels.map((x:any)=>Number(x?.difficulty));
    }
    const masterSpec={
      id:Number(masters[0].id),world_id:Number(masters[0].world_id),
      type:String(masters[0].type),allowed_difficulties:allowedDifficulties
    };
    try{
     validateStoryMasterRequest(masterSpec,{
       quest_id:clearRequest.questId,native_stage_id:clearRequest.nativeStageId,
       clear_kind:clearRequest.clearKind,request_key:clearRequest.requestKey});
    }catch(e){return fail(409,e instanceof Error?e.message:"Invalid story completion identity");}

    // First bind every accepted request key to one immutable completion
    // identity. This makes network retries safe without allowing key reuse.
    const receipt=await tx`select quest_id,native_stage_id,clear_kind
      from saomd.story_clear_receipts
      where player_id=${user} and request_key=${clearRequest.requestKey}`;
    if(receipt.length){
     const sameNative=(receipt[0].native_stage_id===null&&clearRequest.nativeStageId===null)||
       Number(receipt[0].native_stage_id)===clearRequest.nativeStageId;
     if(Number(receipt[0].quest_id)!==clearRequest.questId||
        String(receipt[0].clear_kind)!==clearRequest.clearKind||!sameNative)
      fail(409,"Story request key already used with different parameters");
     let progress;
     try{progress=computeStoryProgress(appearance,beforeIds);}
     catch{return fail(409,"Registered main-story progression is inconsistent");}
     return {...progress,playerId:user,acknowledged:true,idempotentReplay:true,
       stateChanged:false,clearedQuestId:clearRequest.questId,
       clearKind:clearRequest.clearKind,nativeStageId:clearRequest.nativeStageId};
    }

    const already=await tx`select quest_id,canonical_stage_id,clear_kind,native_stage_id
      from saomd.story_quest_clears
      where player_id=${user} and quest_id=${clearRequest.questId}`;
    if(already.length){
     // Repeated original callbacks after an already-committed clear are safe.
     // Bind this request key as a receipt but never rewrite the first clear.
     await tx`insert into saomd.story_clear_receipts(
         player_id,request_key,quest_id,native_stage_id,clear_kind)
       values(${user},${clearRequest.requestKey},${clearRequest.questId},
         ${clearRequest.nativeStageId},${clearRequest.clearKind})`;
     let progress;
     try{progress=computeStoryProgress(appearance,beforeIds);}
     catch{return fail(409,"Registered main-story progression is inconsistent");}
     return {...progress,playerId:user,acknowledged:true,idempotentReplay:false,
       alreadyCleared:true,stateChanged:false,
       clearedQuestId:clearRequest.questId,
       canonicalStageId:Number(already[0].canonical_stage_id),
       clearKind:String(already[0].clear_kind),
       nativeStageId:already[0].native_stage_id===null?null:Number(already[0].native_stage_id)};
    }

    let accepted;
    try{
     accepted=validateMainStoryClear(
       appearance,beforeIds,
       masterSpec,
       {quest_id:clearRequest.questId,native_stage_id:clearRequest.nativeStageId,
        clear_kind:clearRequest.clearKind,request_key:clearRequest.requestKey});
    }catch(e){return fail(409,e instanceof Error?e.message:"Quest is still locked");}

    await tx`insert into saomd.story_quest_clears(
        player_id,quest_id,canonical_stage_id,native_stage_id,clear_kind,
        request_key,client_build)
      values(${user},${clearRequest.questId},${accepted.canonicalStageId},
        ${clearRequest.nativeStageId},${clearRequest.clearKind},
        ${clearRequest.requestKey},555)`;
    await tx`insert into saomd.story_clear_receipts(
        player_id,request_key,quest_id,native_stage_id,clear_kind)
      values(${user},${clearRequest.requestKey},${clearRequest.questId},
        ${clearRequest.nativeStageId},${clearRequest.clearKind})`;

    let progress;
    try{progress=computeStoryProgress(appearance,[...beforeIds,clearRequest.questId]);}
    catch{return fail(409,"Registered main-story progression is inconsistent after clear");}
    return {...progress,playerId:user,acknowledged:true,idempotentReplay:false,
      alreadyCleared:false,stateChanged:true,
      clearedQuestId:clearRequest.questId,
      canonicalStageId:accepted.canonicalStageId,
      clearKind:clearRequest.clearKind,nativeStageId:clearRequest.nativeStageId};
   });
   return response(result);
  }
  if(method==="GET"&&path==="/v1/catalog/characters"){const {limit,offset}=page(url,200);return response(await sql`select * from saomd.characters order by id limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/catalog/equipment"){const {limit,offset}=page(url,200);return response(await sql`select * from saomd.equipment order by id limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/catalog/quests"){const {limit,offset}=page(url,200);return response(await sql`select id,name,world_id from saomd.quests order by id limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/catalog/sources")return response(await sql`select * from saomd.asset_sources order by name`);
  let match=path.match(/^\/v1\/catalog\/([^/]+)\/records$/);
  if(method==="GET"&&match){const {limit,offset}=page(url,50,20);return response(await sql`select collection,ordinal,record_key,payload from saomd.master_records where source_name=${decodeURIComponent(match[1])} order by collection,ordinal limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/town/hub"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const cfg=await sql`select mission_visible,shop_visible,announcement_placement,revision
     from saomd.town_hub_config where id=1`;
   if(cfg.length!==1)fail(409,"Town hub configuration unavailable");
   const promos=Number(req.headers.get('X-SAOMD-Client-Build'))>=61068 ?
     await scheduledTownPromos(sql,user) : await sql`select b.id,b.name,b.historical_source_id,
       p.master_banner_id,p.image_file,p.action_kind,
       extract(epoch from b.starts_at)::double precision as starts_at_epoch,
       extract(epoch from b.ends_at)::double precision as ends_at_epoch,
       s.manifest_path,s.manifest_revision
     from saomd.banners b
     join saomd.town_promo_catalog p
       on p.source_target_id=b.historical_source_id
     join saomd.town_promo_status s on s.banner_id=b.id and s.status='ready'
     join saomd.content_assets a on a.path=s.manifest_path and a.active and a.data is not null
     where b.active
       and b.provenance in ('historical_verified','personal_standard_fallback')
       and b.starts_at is not null and b.ends_at is not null
       and b.starts_at<=now() and b.ends_at>now()
     order by b.starts_at desc,b.id asc
     limit 16`;
   return response({
     scope:"registered-town-hub-v1",build:555,revision:Number(cfg[0].revision),
     buttons:[
       {id:"mission",label:"MISSION",visible:cfg[0].mission_visible===true},
       {id:"shop",label:"SHOP",visible:cfg[0].shop_visible===true}
     ],
     announcement:{placement:String(cfg[0].announcement_placement)},
     promos:promos.map((p:any)=>({
       kind:String(p.action_kind),banner_id:String(p.id),title:String(p.name),
       source_target_id:Number(p.historical_source_id),
       master_banner_id:Number(p.master_banner_id),
       image_file:String(p.image_file),cache_path:String(p.manifest_path),
       manifest_revision:Number(p.manifest_revision),
       starts_at:Number(p.starts_at_epoch),ends_at:Number(p.ends_at_epoch)
     }))
   });
  }
  if(method==="GET"&&path==="/v1/scout/catalog"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const gates=await sql`select * from saomd.banners
     where id=${DEFAULT_ID} and active and provenance='personal'`;
   if(gates.length!==1)fail(409,"Default Scout banner is unavailable");
   const fallbackPool=await sql`select p.character_id,p.weight,c.rarity
     from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
     where p.banner_id=${gates[0].id} order by p.character_id`;
   let fallback;
   try{fallback=defaultScoutCatalogFromRows(gates[0],fallbackPool,null);}
   catch{return fail(409,"Default Scout catalogue is incomplete");}
   const scheduled=await sql`select b.* from saomd.banners b
     where b.active and b.provenance in ('historical_verified','personal_standard_fallback')
     and b.starts_at is not null and b.ends_at is not null
     and b.starts_at<=now() and b.ends_at>now()
     and b.step_rules is null and b.draw_options is not null
     order by b.starts_at desc,b.id asc limit 128`;
   const records:any[]=[{bundle:fallback,digest:await digest(JSON.stringify(fallback.canonical))}];
   for(const source of scheduled){
    const pool=await sql`select p.character_id,p.weight,c.rarity
      from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
      where p.banner_id=${source.id} order by p.character_id`;
    try{
     const bundle=scheduledScoutCatalogFromRows(gates[0],pool,source);
     records.push({bundle,digest:await digest(JSON.stringify(bundle.canonical))});
    }catch{}
   }
   const rollout=await sql`select enabled,max_count from saomd.registered_scout_rollout
     where player_id=${user}`;
   if(url.searchParams.get('capability')==='step_up_v1'&&records.length<128&&
      rollout[0]?.enabled===true&&Number(rollout[0].max_count)===11){
    const pilot=await registeredStepUpRecord(sql,user,gates[0]);
    if(pilot)records.push(pilot);
   }
   const menuDigest=await digest(JSON.stringify(records.map(r=>r.bundle.canonical)));
   const baseCatalog=composeLiveScoutMenu(records,menuDigest);
   const pilotEnabled=baseCatalog.drawsEnabled===true&&
     rollout.length===1&&rollout[0].enabled===true;
   const pilotMaxCount=pilotEnabled?Number(rollout[0].max_count):0;
   const promoRows=Number(req.headers.get('X-SAOMD-Client-Build'))>=61068
    ? (await scheduledTownPromos(sql,user)).map((row:any)=>({...row,banner_id:row.id,source_target_id:row.historical_source_id}))
    : await sql`select s.banner_id,s.source_target_id,s.manifest_path,
       s.manifest_revision,p.master_banner_id,p.image_file,p.action_kind
     from saomd.town_promo_status s
     join saomd.town_promo_catalog p on p.source_target_id=s.source_target_id
     join saomd.content_assets a on a.path=s.manifest_path
     where s.status='ready' and a.active and a.data is not null`;
   const promoByBanner=new Map(promoRows.map((row:any)=>[String(row.banner_id),row]));
   return response({...baseCatalog,drawsEnabled:pilotEnabled,pilotMaxCount,
     banners:baseCatalog.banners.map((entry:any)=>{
       const sourceId=entry.scheduledSourceBannerId??null;
       const promo=sourceId?promoByBanner.get(String(sourceId)):null;
       return {...entry,drawsEnabled:pilotEnabled,
         townPromo:promo?{
           masterBannerId:Number(promo.master_banner_id),
           sourceTargetId:Number(promo.source_target_id),
           imageFile:String(promo.image_file),
           cachePath:String(promo.manifest_path),
           manifestRevision:Number(promo.manifest_revision),
           actionKind:String(promo.action_kind)
         }:null};
     })});
  }
  if(method==="GET"&&path==="/v1/banners")return response(await sql`select * from saomd.banners where id<>${STEP_UP_PILOT_ID} and active and (provenance='personal' or (provenance in ('historical_verified','personal_standard_fallback') and starts_at is not null and ends_at is not null and starts_at<=now() and ends_at>now())) order by id`);
  if(method==="GET"&&path==="/v1/historical-banners"){
   const banners=await sql`select id,name,provenance,historical_source_id,historical_art_file,draw_options,step_rules,
    extract(epoch from starts_at)::double precision as starts_at_epoch,
    extract(epoch from ends_at)::double precision as ends_at_epoch
    from saomd.banners where provenance in ('historical_verified','personal_standard_fallback') and active
    and starts_at is not null and ends_at is not null
    and starts_at<=now() and ends_at>now() order by id`;
   const out:any[]=[];
   for(const banner of banners){
    const releaseWindow={starts_at:Number(banner.starts_at_epoch),ends_at:Number(banner.ends_at_epoch)};
    const pool=await sql`select p.character_id,p.weight,c.rarity from saomd.banner_pool p
      join saomd.characters c on c.id=p.character_id where p.banner_id=${banner.id} order by p.character_id`;
    if(!pool.length){
     out.push({id:banner.id,name:banner.name,provenance:banner.provenance,source_target_id:banner.historical_source_id,
      art_file:banner.historical_art_file,mode:"invalid",client_playable:false,reason:"empty-pool",
      release_window:releaseWindow,pool_character_ids:[]});
     continue;
    }
    if(banner.draw_options){
     try{
      const rules=normalRules(banner.draw_options);
      out.push({id:banner.id,name:banner.name,provenance:banner.provenance,source_target_id:banner.historical_source_id,
       art_file:banner.historical_art_file,mode:"normal",client_playable:true,revision:rules.revision,
       options:rules.options,sources:rules.sources,release_window:releaseWindow,pool_character_ids:pool.map(r=>r.character_id)});
     }catch{
      out.push({id:banner.id,name:banner.name,provenance:banner.provenance,source_target_id:banner.historical_source_id,
       art_file:banner.historical_art_file,mode:"invalid",client_playable:false,reason:"invalid-normal-rules",release_window:releaseWindow,
       pool_character_ids:pool.map(r=>r.character_id)});
     }
    }else{
     try{
      const first=stepPlan(banner.step_rules,0,pool);
      if(!first)throw Error("empty step-up sequence");
      out.push({id:banner.id,name:banner.name,provenance:banner.provenance,source_target_id:banner.historical_source_id,
       art_file:banner.historical_art_file,mode:"step_up",client_playable:true,
       revision:first.revision,sources:banner.step_rules?.sources??[],release_window:releaseWindow,
       pool_character_ids:pool.map(r=>r.character_id)});
     }catch{
      out.push({id:banner.id,name:banner.name,provenance:banner.provenance,source_target_id:banner.historical_source_id,
       art_file:banner.historical_art_file,mode:"invalid",client_playable:false,
       reason:"invalid-step-up-rules",release_window:releaseWindow,pool_character_ids:pool.map(r=>r.character_id)});
     }
    }
   }
   return response(out);
  }
  match=path.match(/^\/v1\/banners\/([^/]+)\/step-up$/);
  if(method==="GET"&&match){
   const bannerId=decodeURIComponent(match[1]);
   return response(await sql.begin(async tx=>{
    await tx`select id from saomd.players where id=${user} for update`;
    const banners=await tx`select * from saomd.banners where id=${bannerId} and active and (provenance='personal' or (provenance in ('historical_verified','personal_standard_fallback') and starts_at is not null and ends_at is not null and starts_at<=now() and ends_at>now())) for share`;
    if(!banners.length||!banners[0].step_rules)fail(404,"Step-up banner is unavailable");
    const pool=await tx`select p.character_id,p.weight,c.name,c.rarity,c.attribute from saomd.banner_pool p join saomd.characters c on c.id=p.character_id where banner_id=${bannerId} order by character_id for share of p`;
    const completed=Number((await tx`select count(*) as n from saomd.draws where player_id=${user} and banner_id=${bannerId} and response ? 'step_up'`)[0].n);
    const planned=planStep(banners[0].step_rules,completed,pool);
    return {banner_id:bannerId,...quote(planned),side_options:sideOptions(banners[0].step_rules)};
   }));
  }
  match=path.match(/^\/v1\/banners\/([^/]+)\/rates$/);
  if(method==="GET"&&match){
   const id=decodeURIComponent(match[1]);
   const configured=await sql`select step_rules from saomd.banners where id=${id} and active and (provenance='personal' or (provenance in ('historical_verified','personal_standard_fallback') and starts_at is not null and ends_at is not null and starts_at<=now() and ends_at>now()))`;
   if(!configured.length)fail(404,"Banner is not available");
   if(configured[0]?.step_rules)fail(409,"Use the step-up quote for slot-specific rates");
   const rows=await sql`select p.character_id,c.name,c.rarity,p.weight from saomd.banner_pool p join saomd.characters c on c.id=p.character_id where p.banner_id=${id} order by p.character_id`;
   if(!rows.length)fail(404,"No pool for this banner");
   const total=rows.reduce((n,r)=>n+r.weight,0);
   return response({banner_id:id,total_weight:total,items:rows.map(r=>({...r,probability:r.weight/total}))});
  }
  if(method==="POST"&&path==="/v1/gacha/draw"){
   const b=await body(req);
   fields(b,["banner_id","count","request_key","expected_sequence","rules_revision","expected_cost","expected_catalog_digest"]);
   const bannerId=str(b.banner_id,"banner_id"),requestKey=key(b.request_key),count=integer(b.count??1,"count",1,11);
   const catalogDigest=b.expected_catalog_digest===undefined?null:
     (/^[0-9a-f]{64}$/.test(String(b.expected_catalog_digest))?
       String(b.expected_catalog_digest):fail(422,"Invalid Scout catalogue revision"));
   if(count!==1&&count!==10&&count!==11)fail(422,"Count must be 1, 10 or 11");
   const hasRule=b.expected_sequence!==undefined||b.rules_revision!==undefined||b.expected_cost!==undefined;
   const ruleRequest=hasRule?{
    sequence:b.expected_sequence===undefined?null:integer(b.expected_sequence,"expected_sequence",1,2147483647),
    revision:integer(b.rules_revision,"rules_revision",1,2147483647),
    cost:integer(b.expected_cost,"expected_cost",0,2147483647)}:null;
   const result=await sql.begin(async tx=>{
    const wallet=(await tx`select diamonds from saomd.players where id=${user} for update`)[0];
    const old=await tx`select banner_id,pull_count,response from saomd.draws where player_id=${user} and request_key=${requestKey}`;
    if(old.length){
     const saved=old[0].response.step_up?.request??old[0].response.step_up_side?.request??old[0].response.historical_normal?.request??null;
     // Preserve the exact quoted catalogue across idempotent replays.
     const oldDigest=old[0].response.expected_catalog_digest??null;
     if(old[0].banner_id!==bannerId||old[0].pull_count!==count||
        !sameRuleRequest(saved,ruleRequest)||oldDigest!==catalogDigest)
      fail(409,"Request key already used with different parameters");
     return old[0].response;
    }
    let banner:any,pool:postgres.Row[],catalogueCost:number|null=null;
    let registeredStepPlan=null;
    let scheduledSourceBannerId:string|null=null,scheduledSourceTargetId:number|null=null;
    if(catalogDigest!==null){
     if(bannerId!==DEFAULT_ID)fail(409,"Catalogue revision not supported for this banner");
     const gates=await tx`select * from saomd.banners
       where id=${DEFAULT_ID} and active and provenance='personal' for share`;
     if(gates.length!==1||gates[0].registered_live_draw_enabled!==true)
      fail(409,"Registered in-game Scout draws are not enabled");
     const rollout=await tx`select enabled,max_count from saomd.registered_scout_rollout
       where player_id=${user} for share`;
     if(rollout.length!==1||rollout[0].enabled!==true||
        ![1,11].includes(Number(rollout[0].max_count))||
        count>Number(rollout[0].max_count))
      fail(409,"Registered Scout count is not enabled for this player");
     const candidates:any[]=[];
     const fallbackPool=await tx`select p.character_id,p.weight,c.rarity,c.name,c.attribute
       from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
       where banner_id=${gates[0].id} order by character_id for share of p`;
     try{
      const bundle=defaultScoutCatalogFromRows(gates[0],fallbackPool,null);
      candidates.push({source:null,pool:fallbackPool,bundle,
       digest:await digest(JSON.stringify(bundle.canonical))});
     }catch{fail(409,"Default Scout catalogue is incomplete");}
     const scheduled=await tx`select * from saomd.banners
       where active and provenance in ('historical_verified','personal_standard_fallback')
       and starts_at is not null and ends_at is not null
       and starts_at<=now() and ends_at>now()
       and step_rules is null and draw_options is not null
       order by starts_at desc,id asc limit 128 for share`;
     for(const source of scheduled){
      const sourcePool=await tx`select p.character_id,p.weight,c.rarity,c.name,c.attribute
        from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
        where p.banner_id=${source.id} order by p.character_id for share of p`;
      try{
       const bundle=scheduledScoutCatalogFromRows(gates[0],sourcePool,source);
       candidates.push({source,pool:sourcePool,bundle,
        digest:await digest(JSON.stringify(bundle.canonical))});
      }catch{}
     }
     const pilot=count===11&&!candidates.some(x=>x.digest===catalogDigest)?await registeredStepUpRecord(tx,user,gates[0]):null;
     if(pilot)candidates.push(pilot);
     const selected=candidates.find(x=>x.digest===catalogDigest);
     if(!selected)fail(409,"Scout catalogue changed; reopen before draw");
     banner=selected.source??gates[0];pool=selected.pool;
     scheduledSourceBannerId=selected.source?String(selected.source.id):null;
     scheduledSourceTargetId=selected.source&&
       Number.isSafeInteger(Number(selected.source.pilot_source_id??selected.source.historical_source_id))?
       Number(selected.source.pilot_source_id??selected.source.historical_source_id):null;
     const option=selected.bundle.display.prices.find((x:any)=>x.count===count);
     if(!option)fail(409,"Requested Scout count is unavailable");
     catalogueCost=Number(option.cost);
     registeredStepPlan=selected.bundle.plan??null;
    }else{
     if(bannerId===STEP_UP_PILOT_ID)fail(409,"Use the registered Step-Up test catalogue");
     const banners=await tx`select * from saomd.banners where id=${bannerId} and active and
       (provenance='personal' or (provenance in ('historical_verified','personal_standard_fallback')
       and starts_at is not null and ends_at is not null and starts_at<=now() and ends_at>now())) for share`;
     if(!banners.length)fail(404,"Banner is not available");
     banner=banners[0];
     pool=await tx`select p.character_id,p.weight,c.name,c.rarity,c.attribute
       from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
       where banner_id=${bannerId} order by character_id for share of p`;
     if(!pool.length)fail(409,"Banner pool is empty");
    }
    let stepPlanValue=registeredStepPlan,stepSide=null,historical=null,cost:number;
    if(catalogueCost!==null){
     if(ruleRequest)fail(409,"Scheduled live Scout is already bound by catalogue digest");
     cost=catalogueCost;
    }else if(banner.step_rules){
     const sides=sideOptions(banner.step_rules);
     const side=ruleRequest?.sequence===null?sides.find((o:{count:number,cost:number})=>o.count===count):null;
     if(side){
      if(!ruleRequest||ruleRequest.revision!==banner.step_rules.revision||ruleRequest.cost!==side.cost)
       fail(409,"Step-up side option changed; refresh before confirming");
      cost=side.cost;
      stepSide={request:ruleRequest,revision:banner.step_rules.revision};
     }else{
      const completed=Number((await tx`select count(*) as n from saomd.draws where player_id=${user} and banner_id=${bannerId} and response ? 'step_up'`)[0].n);
      stepPlanValue=planStep(banner.step_rules,completed,pool);
      if(!stepPlanValue)fail(409,"Step-up sequence is complete");
      if(!ruleRequest||ruleRequest.sequence===null||ruleRequest.sequence!==stepPlanValue.sequence||
         ruleRequest.revision!==stepPlanValue.revision||ruleRequest.cost!==stepPlanValue.cost||count!==stepPlanValue.count)
       fail(409,"Step-up quote changed; refresh before confirming");
      cost=stepPlanValue.cost;
     }
    }else if(banner.draw_options){
     if(!["historical_verified","personal_standard_fallback"].includes(banner.provenance))fail(409,"Quoted Scout provenance is unsupported");
     let option;
     try{option=normalPlan(banner.draw_options,count);}
     catch{fail(409,"Incomplete or invalid quoted Scout configuration; draw disabled");}
     if(!ruleRequest||ruleRequest.sequence!==null||ruleRequest.revision!==option.revision||ruleRequest.cost!==option.cost)
      fail(409,"Scout quote changed; refresh before confirming");
     cost=option.cost;
     historical={request:ruleRequest,revision:option.revision};
    }else{
     if(ruleRequest)fail(409,"This banner does not use a quoted rule contract");
     cost=banner.cost*count;
    }
    if(wallet.diamonds<cost)fail(409,"Not enough personal-use diamonds");
    const results=[];
    for(let i=0;i<count;i++){
     const selected=pick(stepPlanValue?slotPool(stepPlanValue,i):pool);
     const owned=(await tx`insert into saomd.inventory(player_id,character_id,copies) values(${user},${selected.character_id},1) on conflict(player_id,character_id) do update set copies=saomd.inventory.copies+1 returning copies`)[0];
     const reward=owned.copies>1?duplicateReward(selected):null;
     if(reward)await tx`insert into saomd.item_inventory(player_id,item_id,amount,updated_at)
       values(${user},${reward.item_id},${reward.amount},now())
       on conflict(player_id,item_id) do update set amount=saomd.item_inventory.amount+excluded.amount,updated_at=now()`;
     results.push({character_id:selected.character_id,name:selected.name,rarity:selected.rarity,
       attribute:selected.attribute,copies:owned.copies,is_new:owned.copies===1,
       replace_item_id:reward?.item_id??0,replace_item_amount:reward?.amount??0});
    }
    const balance=wallet.diamonds-cost,id=crypto.randomUUID();
    const result={draw_id:id,banner_id:bannerId,cost,balance,results,
     ...(catalogDigest!==null?{expected_catalog_digest:catalogDigest,
       scheduled_source_banner_id:scheduledSourceBannerId,
       scheduled_source_target_id:scheduledSourceTargetId}:{}),
     ...(stepPlanValue?{step_up:{request:ruleRequest,step:stepPlanValue.step,sequence:stepPlanValue.sequence,revision:stepPlanValue.revision}}:{}),
     ...(stepSide?{step_up_side:stepSide}:{}),
     ...(historical?{historical_normal:historical}:{})};
    await tx`update saomd.players set diamonds=${balance} where id=${user}`;
    await tx`insert into saomd.draws(id,player_id,request_key,banner_id,pull_count,cost,response) values(${id},${user},${requestKey},${bannerId},${count},${cost},${tx.json(result)})`;
    await tx`insert into saomd.currency_ledger(id,player_id,delta,balance_after,reason,request_key) values(${crypto.randomUUID()},${user},${-cost},${balance},${"gacha:"+bannerId},${"draw:"+requestKey})`;
    return result;
   });
   return response(result);
  }
  if(method==="GET"&&path==="/v1/inventory"){const {limit,offset}=page(url,200);return response(await sql`select i.character_id,c.name,c.rarity,i.copies,i.level from saomd.inventory i join saomd.characters c on c.id=i.character_id where player_id=${user} order by i.character_id limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/item-inventory"){const {limit,offset}=page(url,200);return response(await sql`select item_id,amount,updated_at from saomd.item_inventory where player_id=${user} order by item_id limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/gacha/history"){const {limit,offset}=page(url,100,20);return response(await sql`select id,created_at,response from saomd.draws where player_id=${user} order by created_at desc,id desc limit ${limit} offset ${offset}`);}
  match=path.match(/^\/v1\/gacha\/history\/([^/]+)$/);
  if(method==="GET"&&match){const rows=await sql`select id,created_at,response from saomd.draws where id=${uuid(match[1])} and player_id=${user}`;if(!rows.length)fail(404,"Draw not found");return response(rows[0]);}
  if(method==="GET"&&path==="/v1/wallet/ledger"){const {limit,offset}=page(url);return response(await sql`select id,delta,balance_after,reason,created_at from saomd.currency_ledger where player_id=${user} order by created_at desc,id desc limit ${limit} offset ${offset}`);}
  if(method==="GET"&&path==="/v1/ranking/events")return response(await sql`select * from saomd.ranking_events where active order by id`);
  if(method==="POST"&&path==="/v1/ranking/runs"){
   const b=await body(req);fields(b,["event_id","request_key","score","duration_ms","quest_id"]);
   const eventId=str(b.event_id,"event_id"),requestKey=key(b.request_key),score=integer(b.score,"score",0,1_000_000_000),duration=integer(b.duration_ms,"duration_ms",1,86400000),quest=b.quest_id==null?null:integer(b.quest_id,"quest_id",1,4294967295);
   return response(await sql.begin(async tx=>{
    await tx`select id from saomd.players where id=${user} for update`;
    const old=await tx`select * from saomd.ranking_runs where player_id=${user} and request_key=${requestKey}`;
    if(old.length){if(old[0].event_id!==eventId||old[0].score!==score||old[0].duration_ms!==duration||old[0].quest_id!==quest)fail(409,"Request key already used with different parameters");return old[0];}
    const events=await tx`select * from saomd.ranking_events where id=${eventId} and active for share`;
    if(!events.length)fail(404,"Ranking event is not available");if(score>events[0].score_cap||duration>events[0].max_duration_ms)fail(422,"Run exceeds personal event limits");
    if(quest!==null&&!(await tx`select id from saomd.quests where id=${quest}`).length)fail(422,"Unknown quest");
    const id=crypto.randomUUID();const row=(await tx`insert into saomd.ranking_runs(id,player_id,event_id,request_key,score,duration_ms,quest_id) values(${id},${user},${eventId},${requestKey},${score},${duration},${quest}) returning *`)[0];
    if(quest!==null)await tx`insert into saomd.quest_progress(player_id,quest_id,clear_count,best_duration_ms,last_run_id) values(${user},${quest},1,${duration},${id}) on conflict(player_id,quest_id) do update set clear_count=saomd.quest_progress.clear_count+1,best_duration_ms=least(saomd.quest_progress.best_duration_ms,excluded.best_duration_ms),last_run_id=excluded.last_run_id`;
    return row;
   }));
  }
  if(method==="GET"&&path==="/v1/ranking/runs"){const {limit,offset}=page(url);return response(await sql`select * from saomd.ranking_runs where player_id=${user} order by created_at desc,id desc limit ${limit} offset ${offset}`);}
  match=path.match(/^\/v1\/ranking\/runs\/([^/]+)$/);
  if(method==="GET"&&match){const rows=await sql`select * from saomd.ranking_runs where id=${uuid(match[1])} and player_id=${user}`;if(!rows.length)fail(404,"Run not found");return response(rows[0]);}
  match=path.match(/^\/v1\/ranking\/([^/]+)\/leaderboard$/);
  if(method==="GET"&&match)return response((await sql`select id,score,duration_ms,quest_id,created_at from saomd.ranking_runs where event_id=${decodeURIComponent(match[1])} and player_id=${user} order by score desc,duration_ms,created_at,id limit 1`).map(r=>({...r,rank:1})));
  if(method==="GET"&&path==="/v1/progress"){const {limit,offset}=page(url,200);return response(await sql`select * from saomd.quest_progress where player_id=${user} order by quest_id limit ${limit} offset ${offset}`);}
  if(method==="PUT"&&path==="/v1/town/presence"){
   if(!users[0].player_code)fail(409,"Registered account required");
   let p;try{p=validateTownPresenceInput(await body(req));}catch(e){return fail(422,e instanceof Error?e.message:"Invalid Town presence");}
   const result=await sql.begin(async tx=>{
    await tx`select pg_advisory_xact_lock(hashtext(${p.room_id}))`;
    await tx`delete from saomd.town_presence where lease_expires_at<=now()`;
    const owned=await tx`select 1 from saomd.inventory where player_id=${user} and character_id=${p.character_id}`;
    if(owned.length!==1)fail(422,"Town character must be owned by this player");
    const occupants=await tx`select player_id from saomd.town_presence where room_id=${p.room_id} and lease_expires_at>now() and player_id<>${user}`;
    if(occupants.length>=1)fail(409,"Town pilot room is full");
    await tx`insert into saomd.town_presence(player_id,room_id,character_id,x,y,facing,lease_expires_at,updated_at)
      values(${user},${p.room_id},${p.character_id},${p.x},${p.y},${p.facing},now()+interval '8 seconds',now())
      on conflict(player_id) do update set room_id=excluded.room_id,character_id=excluded.character_id,
        x=excluded.x,y=excluded.y,facing=excluded.facing,lease_expires_at=excluded.lease_expires_at,updated_at=now()`;
    return {version:1,build:555,scope:"p437-two-player-town-presence",room_id:p.room_id,lease_ms:8000};
   });
   return response(result);
  }
  if(method==="GET"&&path==="/v1/town/presence"){
   if(!users[0].player_code)fail(409,"Registered account required");
   const room=url.searchParams.get("room_id")??"";
   if(!/^town-[a-z0-9_-]{1,32}$/.test(room))fail(422,"Invalid room_id");
   const rows=await sql`select t.player_id,p.display_name,t.character_id,t.x,t.y,t.facing,t.updated_at
     from saomd.town_presence t join saomd.players p on p.id=t.player_id
     where t.room_id=${room} and t.lease_expires_at>now() and t.player_id<>${user}
     order by t.updated_at desc limit 1`;
   return response({version:1,build:555,scope:"p437-two-player-town-presence",room_id:room,peer:rows[0]??null});
  }
  if(method==="DELETE"&&path==="/v1/town/presence"){
   await sql`delete from saomd.town_presence where player_id=${user}`;
   return response({version:1,build:555,scope:"p437-two-player-town-presence",left:true});
  }
  fail(404,"Route not found");
 }catch(e){if(e instanceof ApiError||e instanceof GuildError||e instanceof SocialError||e instanceof DeviceTransferError)return response({detail:e.message},e.status);console.error("API failed",e instanceof Error?e.name:"error");return response({detail:"Internal server error"},500);}
});
