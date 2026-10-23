/* Earned item delivery via the original UserItem callback. No formation writes.
 * Completion capture is evidence only until the native result contract is checked.
 * No JNI/HTTPS, reward rolls or database mutations on the rendering thread.
 */
'use strict';
function earnedItemPlan(v,wire,pid,now,itemHash){
 if(!v||v.version!==1||v.build!==555||v.scope!=='registered-earned-item-inventory'||v.complete!==true||
  v.native_user_id!==wire||v.preparedForProcess!==pid||!Number.isSafeInteger(v.preparedAt)||
  now<v.preparedAt||now-v.preparedAt>30000||v.validUntil!==v.preparedAt+30000||
  v.item_source_sha256!==itemHash||!Array.isArray(v.items)||v.items.length>4096)throw Error('Earned inventory not ready');
 const rows=new Map([[50001,0],[50002,0],[50003,0],[50004,0],[50005,0]]);let previous=0;
 for(const r of v.items){if(!r||!Number.isInteger(r.item_id)||r.item_id<=previous||r.item_id>2147483647||!Number.isInteger(r.amount)||r.amount<0||r.amount>2147483647)throw Error('Invalid earned item');previous=r.item_id;rows.set(r.item_id,r.amount);}
 return rows;
}
function nativeClearEligible(run,proof,now){
 return !!(run&&proof&&run.quest_id===Math.floor(proof.stage_id/100)&&proof.stage_id>0&&proof.saved===true&&proof.clear===true&&
  Number.isSafeInteger(proof.savedAt)&&now>=proof.savedAt&&now-proof.savedAt<=30000&&now>=run.started_at&&now-run.started_at<=86400000);
}
function applyEarnedItemPlan(plan,items,read,write){
 if(!(plan instanceof Map)||!(items instanceof Map)||[...plan.keys()].some(id=>!items.has(id)))throw Error('Earned item missing from original loader');
 const old=[...plan].map(([id,amount])=>{const value=read(items.get(id));if(!Number.isInteger(value)||value<0||value>2147483647||!Number.isInteger(amount)||amount<0||amount>2147483647)throw Error('Invalid item amount');return [items.get(id),value,amount];});
 try{for(const [p,,amount] of old){write(p,amount);if(read(p)!==amount)throw Error('Item setter readback');}}
 catch(error){for(const [p,amount] of old)write(p,amount);throw error;}
}
function existingEarnedItemPlan(plan,items){
 // Missing zero-balance objects need no allocation. Positive deliveries must
 // have an existing original object before any quantity can be changed.
 const existing=new Map(),missingZero=[];
 for(const [id,amount] of plan){
  if(items.has(id))existing.set(id,amount);
  else if(amount===0)missingZero.push(id);
  else throw Error('Positive earned item missing from original loader: '+id);
 }
 return {existing,missingZero};
}
function deliverConstructedEarnedItems(plan,items,ops){
 if(!(plan instanceof Map)||!(items instanceof Map)||items.size+plan.size>4096)throw Error('Native inventory extent');
 const missing=[...plan].filter(([id])=>!items.has(id));
 if(missing.length>64)throw Error('Native item construction batch too large');
 for(const [id,amount] of plan)if(!Number.isInteger(id)||id<=0||!Number.isInteger(amount)||amount<0||amount>2147483647||!ops.masterExists(id))throw Error('Unverified item master');
 const combined=new Map(items),created=[];let staging=null,committed=false;
 try{
  for(const [id,amount] of missing){const p=ops.create(id,amount);created.push(p);if(ops.id(p)!==id||ops.read(p)!==amount)throw Error('Constructed item readback');combined.set(id,p);}
  if(missing.length)staging=ops.stage(combined);
  // Existing quantities are rolled back if setter validation or commit fails.
  const old=new Map([...plan].filter(([id])=>items.has(id)).map(([id])=>[id,ops.read(items.get(id))]));
  try{
   applyEarnedItemPlan(plan,combined,ops.read,ops.write);
   if(staging){ops.commit(staging);committed=true;}
  }catch(error){applyEarnedItemPlan(old,items,ops.read,ops.write);throw error;}
  return {created:missing.map(([id])=>id),count:plan.size};
 }finally{
  if(staging)ops.disposeStage(staging,committed);
  if(!committed)for(const p of created)ops.destroy(p);
 }
}
function createTownItemRefreshQueue(now,attempt,report){
 let pending=false,busy=false,last=-Infinity,lastError=null;
 return {
  arm(){pending=true;last=-Infinity;lastError=null;},
  acknowledge(){pending=false;},
  pending(){return pending;},
  pump(){if(!pending||busy||now()-last<500)return false;last=now();busy=true;
   try{attempt();lastError=null;return true;}
   catch(error){const reason=String(error.message).slice(0,100);if(reason!==lastError){report(reason);lastError=reason;}return false;}
   finally{busy=false;}
  }
 };
}
function installQuestRewardsV96(game,env,report,itemHash){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64'||!/^[a-f0-9]{64}$/.test(itemHash))throw Error('Unverified reward image');
 const B=game.base,M=env.Memory,ROOT='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/quest-rewards/';
 const pins=[[0xe38e7c,0xa9bb67fa],[0xe3c86c,0xa9bb67fa],[0xb383d8,0xa9ba6ffc],[0xb2d224,0xa9be4ff4],[0xb6330c,0xa9bb67fa],[0xc8316c,0xa9bc5ff8],[0xe39058,0xa9bc5ff8],[0xb36fd4,0xa9be4ff4]];
 // Existing lifecycle/story interception sites are verified in the packaged
 // ELF, not against runtime instructions already relocated by Interceptor.
 for(const [r,w] of pins)if(B.add(r).readU32()!==w)throw Error('Reward opcode mismatch '+r.toString(16));
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),hooks=[];
 const getApi=nf(0xdce210,'pointer',[]),getAmount=nf(0xb2d224,'int',['pointer']),setAmount=nf(0xb383d8,'void',['pointer','int']);
 const allocate=nf(0x97aeb0,'pointer',['uint64']),release=nf(0x97bf60,'void',['pointer']),releaseArray=nf(0x9874b0,'void',['pointer']);
 const constructQuantity=nf(0xb6330c,'pointer',['pointer']),getData=nf(0xba2194,'pointer',[]),findMaster=nf(0xb36fd4,'pointer',['pointer','uint']);
 const copyVector=nf(0xe39058,'void',['pointer','pointer','pointer']),appendVector=nf(0xc8316c,'void',['pointer','pointer']);
 let proof=null,run=null,resultContext=null,lastSnapshot=0,lastCacheCount=null,logs=0;
 const getContext=nf(0xd5c188,'pointer',[]),getContextId=nf(0xb2c9d0,'uint',['pointer']);
 const status={};
 const log=(event,data={})=>{status[event]={...data,at:Date.now()};write('bridge-status.json',{version:96,scope:'native-earned-item-bridge-status',status});if(logs++<120)report(event,data);};
 const wire=()=>B.add(0x26764f0+16).readU64().toString();
 function readable(p,n){const r=env.Process.findRangeByAddress(p);return !p.isNull()&&r&&r.protection.includes('r')&&p.compare(r.base)>=0&&p.add(n).compare(r.base.add(r.size))<=0;}
 function read(name){let f;try{f=new env.File(ROOT+name,'r');const raw=f.readText(262145);return raw.length<=262144?JSON.parse(raw):null;}catch(_){return null;}finally{if(f)f.close();}}
 function write(name,value){let f;try{f=new env.File(ROOT+name,'w');f.write(JSON.stringify({...value,preparedForProcess:env.Process.id,preparedAt:Date.now()}));f.flush();return true;}catch(_){return false;}finally{if(f)f.close();}}
 function vector(v,ownedDescriptor=false){if(!ownedDescriptor&&!readable(v,24))throw Error('Item vector unreadable');const begin=v.readPointer(),end=v.add(8).readPointer(),bytes=end.sub(begin).toInt32();
  if(bytes<0||bytes%8||bytes>4096*8||bytes&&!readable(begin,bytes))throw Error('Item vector bounds');
  const rows=new Map();for(let i=0;i<bytes;i+=8){const p=begin.add(i).readPointer();if(!readable(p,48))throw Error('Item object unreadable');const id=p.readU32();if(!id||rows.has(id))throw Error('Duplicate item object');rows.set(id,p);}return rows;
 }
 function deliver(api,plan){
  const target=api.add(0xc8),before=vector(target),data=getData();if(data.isNull())throw Error('Item masters not ready');
  const ops={
   masterExists:id=>!findMaster(data,id).isNull(),id:p=>p.readU32(),read:p=>getAmount(p.add(8)),write:(p,n)=>setAmount(p.add(8),n),
   create(id,amount){const p=allocate(48);if(p.isNull())throw Error('Item allocation failed');p.writeByteArray(new Uint8Array(48));
    try{constructQuantity(p.add(8));p.writeU32(id);setAmount(p.add(8),amount);return p;}catch(error){ops.destroy(p);throw error;}},
   destroy(p){const buffer=p.add(8).readPointer();if(!buffer.isNull())releaseArray(buffer);release(p);},
   stage(combined){const v=M.alloc(24);v.writeByteArray(new Uint8Array(24));
    // The descriptor is our retained Memory.alloc(24), which can be cloaked
    // from Process range enumeration. Game buffers and objects stay checked.
    try{copyVector(v,target.readPointer(),target.add(8).readPointer());
     const slot=M.alloc(8);for(const [id,p] of combined)if(!before.has(id)){slot.writePointer(p);appendVector(v,slot);}
     const checked=vector(v,true);if(checked.size!==combined.size||[...combined].some(([id,p])=>!checked.get(id)?.equals(p)))throw Error('Staged item vector readback');
     return {v,old:target.readByteArray(24),oldBuffer:target.readPointer()};
    }catch(error){const buffer=v.readPointer();if(!buffer.isNull())release(buffer);throw error;}},
   commit(staging){M.copy(target,staging.v,24);},
   disposeStage(staging,committed){const buffer=committed?staging.oldBuffer:staging.v.readPointer();if(!buffer.isNull())release(buffer);}
  };
  const result=deliverConstructedEarnedItems(plan,before,ops);if(result.created.length)log('earned-items-original-objects-constructed',{itemIds:result.created});
 }
 function savePayload(map){
  // libc++ ValueMap node key at +16, Value at +40, next at +0; established
  // by the original codec/map destructor. Never serialize string values or
  // credential-like keys, and never follow a saved native pointer later.
  let budget=2048;
  function text(p){if(!readable(p,24))throw Error('Map key bounds');const flag=p.readU8(),length=flag&1?p.add(8).readU64().toNumber():flag>>1,data=flag&1?p.add(16).readPointer():p.add(1);
   if(length<0||length>96||!readable(data,length+1))throw Error('Map key length');return data.readUtf8String(length);}
  function value(p,depth){if(--budget<0||depth>8||!readable(p,16))throw Error('Save complexity limit');const kind=p.add(8).readU32();
   if(kind===0||kind===9)return null;if(kind===1)return p.readU8();if(kind===2)return p.readU32();if(kind===3)return p.readS32();
   if(kind===4||kind===5)return p.readU64().toString();if(kind===6)return p.readFloat();if(kind===7)return p.readDouble();if(kind===8)return p.readU8()!==0;
   if(kind===11)return object(p.readPointer(),depth+1);
   if(kind===10){const v=p.readPointer();if(!readable(v,24))throw Error('Save vector bounds');const begin=v.readPointer(),bytes=v.add(8).readPointer().sub(begin).toInt32();
    if(bytes<0||bytes%16||bytes>32768||bytes&&!readable(begin,bytes))throw Error('Save vector extent');return Array.from({length:bytes/16},(_,i)=>value(begin.add(i*16),depth+1));}
   throw Error('Unverified save value type');
  }
  function object(p,depth){if(depth>8||!readable(p,40))throw Error('Save map bounds');const out={},seen=new Set();let node=p.add(16).readPointer();
   while(!node.isNull()){if(!readable(node,56)||seen.has(node.toString())||seen.size>=512)throw Error('Save map extent');seen.add(node.toString());const key=text(node.add(16));
    if(!/token|auth|credential|password|session|ticket|uuid|key/i.test(key)){if(Object.hasOwn(out,key))throw Error('Duplicate save field');Object.defineProperty(out,key,{value:value(node.add(40),depth+1),enumerable:true});}
    node=node.readPointer();}
   return out;
  }
  return object(map,0);
 }
 function confirmDelivery(api,plan,stamp,missingZero=[]){
  const items=vector(api.add(0xc8));if([...plan].some(([id,amount])=>!items.has(id)||getAmount(items.get(id).add(8))!==amount))throw Error('Installed item readback');
  lastSnapshot=stamp;refreshQueue.acknowledge();write('delivery-readback.json',{version:1,build:555,scope:'native-earned-item-readback',native_user_id:wire(),items:[...plan].map(([item_id,amount])=>({item_id,amount})),formation_changes:false,missing_zero_item_objects:missingZero,complete_master_coverage:missingZero.length===0});
  log('earned-items-native-readback-verified',{count:plan.size,missingZeroItemObjects:missingZero,completeMasterCoverage:missingZero.length===0,formationChanged:false});
 }
 hooks.push(env.Interceptor.attach(B.add(0xe38e7c),{onEnter(args){this.delivery=null;
  try{
   log('earned-items-original-loader-entered');
   if(args[2].readU8()!==1)throw Error('Original item response unsuccessful');const api=args[0].add(8).readPointer();if(!api.equals(getApi()))throw Error('Original item response uses another API');
   const snapshot=read('inventory.json'),plan=earnedItemPlan(snapshot,wire(),env.Process.id,Date.now(),itemHash),items=vector(args[1].readPointer());
   // Only modify already constructed original objects; never allocate, splice or
   // take ownership of UserItem pointers. Reject missing positive deliveries.
   const coverage=existingEarnedItemPlan(plan,items);
   applyEarnedItemPlan(coverage.existing,items,p=>getAmount(p.add(8)),(p,amount)=>setAmount(p.add(8),amount));
   this.delivery={api,plan:coverage.existing,missingZero:coverage.missingZero,stamp:snapshot.preparedAt};log('earned-items-original-loader-prepared',{count:plan.size,formationChanged:false});
  }catch(error){log('earned-items-original-loader-deferred',{reason:String(error.message).slice(0,100)});}
 },onLeave(){if(!this.delivery)return;
  try{const {api,plan,stamp,missingZero}=this.delivery;confirmDelivery(api,plan,stamp,missingZero);
  }catch(_){log('earned-items-native-readback-unverified');}
 }}));
 const refreshQueue=createTownItemRefreshQueue(()=>Date.now(),()=>{
   const snapshot=read('inventory.json'),plan=earnedItemPlan(snapshot,wire(),env.Process.id,Date.now(),itemHash);if(snapshot.preparedAt<=lastSnapshot){refreshQueue.acknowledge();return;}
   const api=getApi();if(!readable(api,0x611))throw Error('Game API not readable yet');if(api.add(0x80).readU64().toString()!=='1')throw Error('Original local inventory owner not ready');
   // Item screens can reuse the GameApi-owned vector without a loader callback.
   // Construct missing entries with original allocation and protected-value code.
   // Stage the native vector before transferring ownership; no profile/formation writes.
   const items=vector(api.add(0xc8));if(items.size!==lastCacheCount){lastCacheCount=items.size;log('earned-items-native-cache-observed',{count:items.size,itemIds:[...items.keys()]});}
   deliver(api,plan);confirmDelivery(api,plan,snapshot.preparedAt);
 },reason=>log('earned-items-town-refresh-deferred',{reason}));
 hooks.push(env.Interceptor.attach(B.add(0xf9275c),{onLeave(){refreshQueue.arm();log('earned-items-town-refresh-armed');refreshQueue.pump();}}));
 hooks.push(env.Interceptor.attach(B.add(0xc9b38c),{onEnter(args){
  try{const p=args[0],q=p.add(0x334).readU32(),d=p.add(0x338).readU8();if(!env.SAOMDCoopCatalogPolicy?.hasQuest(q)||p.add(0x483).readU8()!==3)return;
   refreshQueue.acknowledge();run={quest_id:q,native_difficulty:d,started_at:Date.now(),native_user_id:wire()};proof=null;write('departure.json',{version:1,build:555,...run,formation_changes:false});
  }catch(_){run=null;proof=null;}
 }}));
 // Observe full function entries only. The earlier serializer instruction sites
 // are not standalone function/clear-flag setters and cannot prove a clear.
 hooks.push(env.Interceptor.attach(B.add(0x12bb54c),{onEnter(args){
  resultContext=null;
  try{const ctx=getContext(),context88=getContextId(ctx.add(0x88)),quest=getContextId(ctx.add(0x1a0));
   if(!env.SAOMDCoopCatalogPolicy?.hasQuest(quest))throw Error('Result context mismatch');
   resultContext={quest_id:quest,context_0x88_raw:context88,native_user_id:wire(),observed_at:Date.now()};
   let request=null;try{request=savePayload(args[4]);}catch(_){}
   write('result-request-observation.json',{version:1,build:555,scope:'offline-result-request-observation',...resultContext,request,clear_verified:false,rewards_granted:false,formation_changes:false});
   log('quest-result-driver-observed',{quest,context88Raw:context88,requestAvailable:request!==null});
  }catch(error){log('quest-result-driver-observation-unavailable',{reason:String(error.message).slice(0,100)});}
 }}));
 hooks.push(env.Interceptor.attach(B.add(0xdd4778),{onEnter(args){if(proof){proof.saved=true;proof.savedAt=Date.now();}
  if(run)try{const payload=savePayload(args[1]);write('save-evidence.json',{version:1,build:555,scope:'original-coop-save-evidence',...run,payload,formation_changes:false});log('quest-save-evidence-captured',{fields:Object.keys(payload).length});}catch(_){log('quest-save-evidence-unavailable');}
 }}));
 // No guessed instruction/register value is used as a clear acknowledgement.
 hooks.push(env.Interceptor.attach(B.add(0xe3c86c),{onEnter(args){
  try{log('quest-result-callback-entered',{hasDepart:!!run,success:args[2].readU8()===1});
   const context=resultContext;if(!context||context.native_user_id!==wire()||Date.now()-context.observed_at>30000||args[2].readU8()!==1)return;
   const p=args[1].readPointer();if(!readable(p,0x330)||!p.readPointer().equals(B.add(0x21dca48))||p.add(0x68).readU32()!==context.quest_id)throw Error('Result object mismatch');
   const scalars={};for(const off of [0x7c,0x80,0x84,0x88,0x1c0,0x1d4,0x1f0,0x1f4,0x1f8,0x290])scalars['0x'+off.toString(16)]=p.add(off).readU32();
   write('result-observation.json',{version:1,build:555,scope:'offline-result-object-observation',...context,native_difficulty_raw:p.add(0x6c).readU8(),duration_seconds_raw:p.add(0x70).readFloat(),rank_raw:p.add(0x78).readU8(),scalars_raw:scalars,clear_verified:false,rewards_granted:false,formation_changes:false});
   log('quest-result-object-observed',{quest:context.quest_id,clearVerified:false,rewardsGranted:false});
   if(!nativeClearEligible(run,proof,Date.now())||run.native_user_id!==wire()||p.add(0x6c).readU8()!==run.native_difficulty)return;
   write('completion-evidence.json',{version:1,build:555,scope:'original-coop-result-evidence',...run,proof:{...proof},duration_seconds_raw:p.add(0x70).readFloat(),rank_raw:p.add(0x78).readU8(),scalars_raw:scalars,rewards_granted:false,formation_changes:false});
   log('quest-completion-evidence-captured',{quest:run.quest_id,rewardsGranted:false,formationChanged:false});proof=null;
  }catch(_){log('quest-completion-evidence-deferred');}
 }}));
 let townServiceSeen=false;
 function refreshItemsFromTownTick(){
  if(!townServiceSeen){townServiceSeen=true;refreshQueue.arm();log('earned-items-town-service-observed');}
  return refreshQueue.pump();
 }
 log('quest-rewards-v96-installed',{itemDelivery:true,completionGrants:false,formationChanged:false});return {hooks,refreshItemsFromTownTick};
}
if(typeof module!=='undefined')module.exports={deliverConstructedEarnedItems,existingEarnedItemPlan,earnedItemPlan,applyEarnedItemPlan,nativeClearEligible,createTownItemRefreshQueue,installQuestRewardsV96};
