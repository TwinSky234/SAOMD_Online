/* R5 N-owned original native factory candidate (SOURCE ONLY, not released).
 * An authenticated, complete v0.5a snapshot is the ONLY roster authority.
 * K1 remains byte-identical as the first-boot one-Kirito fallback.
 * Native method RVAs and fields below are taken from ORIGINAL build555 ELF
 * SHA256 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952.
 *
 * The original successful Scout result constructor at 0xe24f20..0xe250e8
 * allocates 0x830 bytes, constructs UserCharacter via 0xb94afc, uses
 * vtable+0x10 to install master, copies id to +0x10, owner to +0x68,
 * calls the protected setter 0xc6f510, and the map hydrator 0xc70dd4;
 * its existing GameApi+0xe0 vector uses original push helper 0xc83084.
 *
 * SCOUT-FIRST candidate preserves ORIGINAL current native gameplay levels,
 * especially starter Kirito LV70. Ownership and native identity remain STRICT,
 * while Level syncing of already-created characters is deferred by user choice.
 * Newly created characters still use the pinned original Scout construction
 * chain and independently validate their own original native readback.
 * This source does NOT yet hook Party/Favourite confirmations or enable the
 * actual Scout UI; it does not remove objects and is not Android-accepted.
 * Sync is allowed at all 21 direct original build555 GameApi+0xE0
 * character-vector callers, each independently verified as a BL to 0xDDA7F0.
 * This includes the device-observed battle caller 0xDAC434 and Member
 * Selection 0x11AC684. Native mutation remains gated by authenticated
 * ownership, exact boot proof and full post-construction readback.
 */
'use strict';
globalThis.SAOMDR5OwnedNativeHydrator=(()=>{
 const B=globalThis.SAOMDR5OriginalVerifierBridge;
 const STARTER=11001,MAX=4096,EXPECTED_MODULE_SIZE=40330480;
 const RV=Object.freeze({
  getter:0xdda7f0,memberGetterCall:0x11ac684,lookupInstance:0xba2194,
  initialKiritoGetterCall:0xe91590,firstRosterRendererGetterCall:0x11b4c40,
  masterLookup:0xb31cf4,readMaster:0xb2c9d0,readLevel:0xb2d224,
  constructor:0xb94afc,scoutVtableRelocation:0x2489528,
  allocateNothrow:0x96eb50,nothrowGOT:0x2487900,
  protectedSet:0xc6f510,hydrate:0xc70dd4,push:0xc83084
 });
 const SYNC_CALLERS=Object.freeze([
  0x00b5853c,0x00b59460,0x00cb0154,0x00da8cc4,0x00dac434,
  0x00e90df0,0x00e90fa0,0x00e91590,
  0x011218c0,0x0112c7dc,0x011a7f04,0x011a91fc,0x011aa35c,
  0x011ac684,0x011b4c40,0x011b8d88,0x011b8e70,0x011b9d94,
  0x013b709c,0x013b8930,0x013ba120
 ]);
 const PIN=Object.freeze([
  [0xe91590,0x97fd2498],[0x11b4c40,0x97f096ec],
  [0x11ac684,0x97f0b85b], // ORIGINAL direct BL 0x11ac684 -> 0xdda7f0
  [0xe24f50,0x52810600], [0xe24f58,0x97ed26fe],
  [0xe24f68,0x97f5bee5], [0xe25020,0xa94ea6c8],
  [0xe25044,0x97f97810], [0xe250ac,0xb9400668],
  [0xe250b4,0xb9001388], [0xe250bc,0xb9400261],
  [0xe250c4,0xd63f0100], [0xe250cc,0xf9003788],
  [0xe250d8,0x97f9290e], [0xe250e4,0x97f92f3c],
  [0xb94afc,0xa9ba6ffc], [0xc6f510,0xa9be4ff4],
  [0xc70dd4,0xa9ba6ffc], [0xc83084,0xa9bc5ff8],
  [0xb2d224,0xa9be4ff4]
 ]);
 const TAG=Memory.allocUtf8String('SAOMD_R5_OWNED');
 let modBase=null,watcher=null,hook=null,active=false,disposed=false,busy=false;
 let published=null,completedEpoch=0,blockedEpoch=0,hasNativeFactory=false,recoveryEpoch=0,cachedRestoreEpoch=0;
 let allocator=null,ctor=null,masterInstance=null,masterLookup=null;
 let readMaster=null,readLevel=null,setLevel=null,hydrate=null,push=null,codec=null,logger=null;
 let nativeCreated=0,levelsVerified=0,completedCount=0,run=0,lastSyncCaller=null;
 let starterBackendSessionId=null,partialNativeMutationRisk=false;
 const lastVerifiedNativeLevels=new Map();
 // The genuine DummyDriver can construct another GameApi roster in the SAME
 // app process (observed K1 second 954-row pass). A global completedEpoch would
 // incorrectly suppress Level1 and acquired characters in that new vector.
 // Key only by the actual original vector HEADER, never catalogue master ID.
 const verifiedByNativeVectorHeader=new Map();
 const observedScoutHeaders=new Map();
 const MAX_VERIFIED_HEADERS=32;
 const safeInt=x=>Number.isSafeInteger(x)&&x>=1&&x<=0x7fffffff;
 function log(event,extra={}){
  const payload='r5-owned-native '+JSON.stringify({event,build:555,
   sourceOnly:true,androidAccepted:false,backendWritten:false,
   nativeSaveWritten:false,...extra});
  try{
   if(!logger)logger=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),'int',
    ['int','pointer','pointer']);
   logger(4,TAG,Memory.allocUtf8String(payload));
  }catch(_){console.log('SAOMD_R5_OWNED '+payload);}
 }
 function publishCompactRegistry(entries,source){
  const registry=globalThis.SAOMDR5CompactNativeRegistry;
  if(registry&&typeof registry.publish==='function')
   registry.publish(entries,source);
 }
 function blTarget(word,at){
  if((word>>>26)!==0x25)return null;
  let offset=word&0x3ffffff;
  if(offset&0x2000000)offset-=0x4000000;
  return at+offset*4;
 }
 function checkOriginal(mod){
  if(Process.arch!=='arm64'||Process.pointerSize!==8||
     mod.size!==EXPECTED_MODULE_SIZE||!base||!mod.base.equals(base))
    throw Error('original K1-pinned ARM64 game not ready');
  // K1 has ALREADY hooked the getter; never compare its patched entry bytes.
  for(const [rva,word] of PIN){
   if(rva===RV.memberGetterCall)continue; // independently verify BL target below
   if((mod.base.add(rva).readU32()>>>0)!==(word>>>0))
    throw Error('original Scout creation opcode drift 0x'+rva.toString(16));
  }
  const calls=[
   ...SYNC_CALLERS.map(site=>[site,RV.getter]),
   [0xe24f58,RV.allocateNothrow],[0xe24f68,RV.constructor],
   [0xe25044,RV.push],[0xe250d8,RV.protectedSet],
   [0xe250e4,RV.hydrate]
  ];
  for(const [site,target] of calls){
   if(blTarget(mod.base.add(site).readU32()>>>0,site)!==target)
    throw Error('original native factory BL mismatch 0x'+site.toString(16));
  }
  if(mod.base.add(RV.nothrowGOT).readPointer().isNull())
   throw Error('original std::nothrow relocation unavailable');
 }
 function stillCurrent(p){
  if(p&&(p.source==='scout-recovery'||p.source==='scout-preresult'))
   return !disposed&&active&&published===p&&p.recoveryEpoch===recoveryEpoch;
  if(p&&p.source==='cached-owned-restore')
   return !disposed&&active&&published===p&&
    p.cachedRestoreEpoch===cachedRestoreEpoch;
  const n=B&&B.current();
  return !!p&&!!n&&B.armed&&!B.disposed&&
    p.epoch===n.epoch&&p.snapshot===n.snapshot;
 }
 function prepare(){
  published=null;completedEpoch=0;
  const n=B&&B.current();
  if(!n||!B.armed)return;
  if(partialNativeMutationRisk)
   throw Error('native partial-update risk requires fresh game process');
  const plan=planOwnedNativeRoster(n.snapshot);
  if(plan.entries.length>MAX||plan.expectedNativeCount!==n.snapshot.count)
   throw Error('owned construction plan count mismatch');
  const currentStarter=plan.entries.find(e=>e.masterId===STARTER);
  if(!currentStarter)throw Error('starter ownership missing');
  if(starterBackendSessionId!==null &&
     starterBackendSessionId!==currentStarter.backendOwnedId)
   throw Error('account changed; fresh game process required');
  for(const e of plan.entries){
   const prior=lastVerifiedNativeLevels.get(e.masterId);
   if(prior!==undefined&&e.level<prior)
    throw Error('stale server level must not roll back verified native progression');
  }
  if(starterBackendSessionId===null)
   starterBackendSessionId=currentStarter.backendOwnedId;
  publishCompactRegistry(plan.entries,'verified-owned-profile');
  published=Object.freeze({epoch:n.epoch,snapshot:n.snapshot,plan});
  log('verified-owned-plan-ready',{expectedNativeCount:plan.expectedNativeCount});
 }
 function publishScoutRecovery(plan){
   if(disposed||!active||partialNativeMutationRisk||!plan||
      plan.scope!=='r5-original-native-scout-delivery-plan'||
      !Number.isSafeInteger(plan.expectedNativeCount)||
      plan.expectedNativeCount<2||plan.expectedNativeCount>MAX||
      !Array.isArray(plan.expectedNativeRows)||
      plan.expectedNativeRows.length!==plan.expectedNativeCount||
      !Array.isArray(plan.newMasterIds))
    throw Error('invalid direct Scout recovery plan');
   const masters=new Set(),locals=new Set(),backend=new Set(),entries=[];
   for(const row of plan.expectedNativeRows){
    if(!row||!Number.isSafeInteger(row.masterId)||row.masterId<1||
       !Number.isSafeInteger(row.localId)||row.localId<1||row.localId>MAX||
       !Number.isSafeInteger(row.backendOwnedId)||row.backendOwnedId<1||
       row.backendOwnedId>0x7fffffff||
       !Number.isSafeInteger(row.expectedBackendLevel)||
       row.expectedBackendLevel<1||row.expectedBackendLevel>1000||
       masters.has(row.masterId)||locals.has(row.localId)||
       backend.has(row.backendOwnedId))
     throw Error('invalid direct Scout recovery row');
    masters.add(row.masterId);locals.add(row.localId);backend.add(row.backendOwnedId);
    entries.push(Object.freeze({localId:row.localId,masterId:row.masterId,
     backendOwnedId:row.backendOwnedId,level:row.expectedBackendLevel}));
   }
   if(!masters.has(STARTER)||entries.find(e=>e.masterId===STARTER).localId!==1)
    throw Error('direct Scout recovery starter missing');
   const compact=new Map([[STARTER,1]]);
   entries.filter(e=>e.masterId!==STARTER)
    .sort((a,b)=>a.backendOwnedId-b.backendOwnedId)
    .forEach((e,i)=>compact.set(e.masterId,i+2));
   for(const row of entries)
    if(row.localId!==compact.get(row.masterId))
     throw Error('direct Scout recovery compact local identity mismatch');
   for(const master of plan.newMasterIds)
    if(!masters.has(master)||master===STARTER)
     throw Error('direct Scout recovery new master invalid');
   publishCompactRegistry(entries,'scout-recovery');
   const generation=++recoveryEpoch;
   const epoch=0x40000000+generation;
   published=Object.freeze({source:'scout-recovery',recoveryEpoch:generation,
    requestKey:plan.requestKey,
    epoch,snapshot:Object.freeze({count:entries.length}),
    plan:Object.freeze({formationRevision:0,entries:Object.freeze(entries),
     expectedNativeCount:entries.length})});
   completedEpoch=0;blockedEpoch=0;
   log('scout-recovery-plan-ready',{expectedNativeCount:entries.length,
    newMasterCount:plan.newMasterIds.length,recoveryEpoch:generation});
   return true;
  }
 function publishCachedOwnedProfile(profile){
   if(disposed||!active||partialNativeMutationRisk||!profile||
      profile.version!==1||profile.build!==555||
      profile.scope!=='registered-owned-profile'||profile.complete!==true||
      !profile.player||typeof profile.player.id!=='string'||
      typeof profile.player.player_code!=='string'||
      !Array.isArray(profile.inventory)||profile.inventory.length<1||
      profile.inventory.length>MAX)
    throw Error('invalid cached authenticated owned profile');
   const masters=new Set(),backend=new Set(),raw=[];
   for(const row of profile.inventory){
    if(!row||!Number.isSafeInteger(row.character_id)||row.character_id<1||
       !Number.isSafeInteger(row.backend_owned_id)||row.backend_owned_id<1||
       row.backend_owned_id>0x7fffffff||
       !Number.isSafeInteger(row.level)||row.level<1||row.level>1000||
       !Number.isSafeInteger(row.copies)||row.copies<1||
       !Number.isSafeInteger(row.rarity)||row.rarity<1||row.rarity>6||
       masters.has(row.character_id)||backend.has(row.backend_owned_id))
     throw Error('invalid cached authenticated owned row');
    masters.add(row.character_id);backend.add(row.backend_owned_id);
    raw.push({masterId:row.character_id,backendOwnedId:row.backend_owned_id,
     level:row.level});
   }
   if(!masters.has(STARTER))throw Error('cached authenticated starter missing');
   const compact=new Map([[STARTER,1]]);
   raw.filter(e=>e.masterId!==STARTER)
    .sort((a,b)=>a.backendOwnedId-b.backendOwnedId)
    .forEach((e,i)=>compact.set(e.masterId,i+2));
   const entries=raw.map(e=>Object.freeze({...e,localId:compact.get(e.masterId)}));
   if(entries.some(e=>!safeInt(e.localId)||e.localId>MAX)||
      entries.find(e=>e.masterId===STARTER).localId!==1)
    throw Error('cached authenticated compact local identity invalid');
   publishCompactRegistry(entries,'cached-owned-restore');
   const generation=++cachedRestoreEpoch;
   const epoch=0x50000000+generation;
   published=Object.freeze({source:'cached-owned-restore',
    cachedRestoreEpoch:generation,epoch,snapshot:Object.freeze({count:entries.length}),
    plan:Object.freeze({formationRevision:0,entries:Object.freeze(entries),
     expectedNativeCount:entries.length})});
   completedEpoch=0;blockedEpoch=0;
   log('cached-owned-restore-plan-ready',{expectedNativeCount:entries.length,
    cachedRestoreEpoch:generation});
   return true;
  }
  function scan(header){
  if(header.isNull())throw Error('null original GameApi vector header');
  const begin=header.readPointer(),end=header.add(8).readPointer();
  if(begin.isNull()||end.compare(begin)<0||
     end.compare(begin.add(MAX*8))>0||
     end.sub(begin).toUInt32()%8)throw Error('unsafe original native vector bounds');
  const entries=[],byMaster=new Map(),byLocal=new Set();
  for(let i=begin;i.compare(end)<0;i=i.add(8)){
   const character=i.readPointer();
   if(character.isNull())throw Error('null native UserCharacter');
   const localId=character.add(0x10).readS32();
   const masterId=Number(readMaster(character.add(0x18)));
   const level=Number(readLevel(character.add(0x70)));
   if(!safeInt(localId)||!safeInt(masterId)||
      !Number.isSafeInteger(level)||level<1||level>1000||
      byMaster.has(masterId)||byLocal.has(localId))
    throw Error('invalid or duplicate existing original UserCharacter');
   const row={character,localId,masterId,level};
   entries.push(row);byMaster.set(masterId,row);byLocal.add(localId);
  }
  if(!header.readPointer().equals(begin)||!header.add(8).readPointer().equals(end))
   throw Error('native vector changed during scan');
  return {entries,byMaster,byLocal};
 }
 function hydrateMissing(header,starter,entry,p){
  if(!stillCurrent(p))throw Error('owned generation changed before constructor');
  // Exact master must exist in the unmodified original 955-record catalogue.
  const db=masterInstance(),definition=masterLookup(db,entry.masterId);
  if(definition.isNull())throw Error('owned master not available in original catalogue');
  const stdNothrow=modBase.add(RV.nothrowGOT).readPointer();
  const character=allocator(0x830,stdNothrow);
  if(character.isNull())throw Error('original UserCharacter allocation failed');
  // Reproduce the actual original Scout-native constructor chain, never clone
  // a C++ object with protected stats/containers or forge master catalogue rows.
  ctor(character);
  // Original Scout UserCharacter constructor at 0xB94AFC installs the
  // vtable from R_AARCH64_RELATIVE relocation 0x2489528 (+0x10). The K1
  // DummyDriver starter invokes the SAME constructor but immediately REPLACES
  // its vtable at original 0x12BE130..0x12BE134. Comparing the two vtable
  // pointers incorrectly rejects every legitimate Scout-earned character.
  const originalScoutVtable=modBase.add(RV.scoutVtableRelocation)
    .readPointer().add(0x10);
  if(!character.readPointer().equals(originalScoutVtable))
   throw Error('original Scout UserCharacter constructor vtable mismatch');
  character.add(0x10).writeS32(entry.localId);
  const originalMasterSetter=new NativeFunction(
   character.readPointer().add(0x10).readPointer(),'void',['pointer','uint']);
  originalMasterSetter(character,entry.masterId);
  // Owner at +0x68 is original 64-bit identity data, not a C pointer.
  // Preserve it exactly; zero may be meaningful in the original DummyDriver.
  const ownerBytes=new Uint8Array(starter.add(0x68).readByteArray(8));
  character.add(0x68).writeByteArray(ownerBytes);
  setLevel(character,entry.level);
  codec.withMap({id:entry.localId,master_character_id:entry.masterId,
    level:entry.level},map=>hydrate(character,map));
  const master=Number(readMaster(character.add(0x18)));
  const level=Number(readLevel(character.add(0x70)));
  if(master!==entry.masterId||level!==entry.level||
     character.add(0x10).readS32()!==entry.localId||
     !new Uint8Array(character.add(0x68).readByteArray(8))
      .every((v,i)=>v===ownerBytes[i]))
   throw Error('original native construction readback mismatch');
  if(!stillCurrent(p))throw Error('owner generation changed before registration');
  const holder=Memory.alloc(8);holder.writePointer(character);
  // Exact original Scout std::vector<UserCharacter*> push helper. This call
  // copies the pointer into GameApi+0xe0 using the game's own allocator.
  push(header,holder);
  nativeCreated++;
 }
 function offerScoutReadback(p,state){
  // Pre-result construction exists only so the ORIGINAL result scene can
  // resolve the newly assigned compact local ID. Do not ACK the durable draw
  // here; full authenticated recovery/ACK still happens after leaving Scout.
  if(p&&(p.source==='cached-owned-restore'||p.source==='scout-preresult'))return false;
  const consumer=p&&p.source==='scout-recovery'?
    globalThis.SAOMDR5ScoutRecoveryNativeReadbackConsumer:
    globalThis.SAOMDR5ScoutNativeReadbackConsumer;
  if(typeof consumer!=='function')return false;
  if(!stillCurrent(p)||state.entries.length!==p.plan.expectedNativeCount)
   throw Error('Scout readback ownership generation/count drift');
  const nativeRows=p.plan.entries.map(e=>{
   const row=state.byMaster.get(e.masterId);
   if(!row||row.localId!==e.localId)
    throw Error('Scout readback native identity drift');
   return Object.freeze({masterId:e.masterId,localId:row.localId,
    protectedNativeLevel:row.level});
  });
  try{
   return consumer(Object.freeze({
    scope:'r5-original-native-owned-vector-readback',
    originalV05aVerifierPassed:true,
    authenticatedOwnedCount:p.snapshot.count,
    nativeOwnedCount:state.entries.length,
    nativeRows:Object.freeze(nativeRows)
   }))===true;
  }catch(_){log('scout-native-readback-consumer-blocked');return false;}
 }
 function sync(header,siteRva){
  let deferredPending=false;
  try{
   deferredPending=typeof globalThis.SAOMDR5ScoutDeferredRecoveryPending==='function'&&
    globalThis.SAOMDR5ScoutDeferredRecoveryPending()===true;
  }catch(_){deferredPending=false;}
  if(deferredPending&&typeof globalThis.SAOMDR5ScoutDeferredRecoveryProvider==='function'){
   try{
    const activated=globalThis.SAOMDR5ScoutDeferredRecoveryProvider(siteRva)===true;
    if(activated)log('scout-deferred-recovery-activated',{siteRva:'0x'+siteRva.toString(16)});
   }catch(_){log('scout-deferred-recovery-provider-blocked');}
  }
  if(!published&&!deferredPending&&
     typeof globalThis.SAOMDR5ScoutCachedOwnedRecoveryProvider==='function'){
   try{globalThis.SAOMDR5ScoutCachedOwnedRecoveryProvider();}catch(_){
    log('cached-owned-restore-provider-blocked');
   }
  }
  const p=published;
  if(disposed||busy||!active||partialNativeMutationRisk||!p||p.epoch===blockedEpoch||
     !stillCurrent(p)||!lastComplete||
     lastComplete.exactOriginalSourceShape!==true||
     lastComplete.starter!==1)return;
  const headerKey=header.toString();
  const previous=verifiedByNativeVectorHeader.get(headerKey);
  // Reject new headers BEFORE allocating any UserCharacter or writing a
  // protected Level. Never discover an over-cap cache in the commit phase.
  if(!previous&&verifiedByNativeVectorHeader.size>=MAX_VERIFIED_HEADERS){
   log('native-vector-header-cap-exceeded');return;
  }
  // Repeat getter for the SAME verified original C++ vector: no redundant
  // native writes. A changed K1 construction generation must first pass a
  // fresh full vector/pointer scan below.
  if(previous&&previous.epoch===p.epoch&&
     previous.k1Run===lastComplete.run){
   // Original profile/native verification may finish BEFORE the async Scout
   // receipt reaches its controller. A rejected/absent consumer is not an
   // ACK. Re-scan current native rows on a later original getter, without
   // allocating, appending, writing Levels or replaying the charged event.
   if(!previous.scoutReadbackConsumed){
    busy=true;
    try{
     const current=scan(header);
     if(offerScoutReadback(p,current))
      verifiedByNativeVectorHeader.set(headerKey,Object.freeze({
       ...previous,scoutReadbackConsumed:true
      }));
    }catch(_){log('cached-scout-native-readback-blocked');}
    finally{busy=false;}
   }
   return;
  }
  busy=true;
  let nativeMutationAttempted=false;
  try{
   const state=scan(header),desired=new Map(p.plan.entries.map(e=>[e.masterId,e]));
   const starter=state.byMaster.get(STARTER);
   if(!starter||starter.localId!==1||state.entries.length>p.plan.expectedNativeCount)
    throw Error('not a valid original K1-owned roster');
   // A native character not represented by the CURRENT validated account
   // cannot be reclassified as owned. Never import offline 952 as baseline.
   for(const row of state.entries){
    const e=desired.get(row.masterId);
    if(!e||e.localId!==row.localId)
     throw Error('existing native character not in authenticated profile');
   }
   // Prevalidate EVERY original master before changing the native roster.
   const db=masterInstance();
   for(const e of p.plan.entries)
    if(masterLookup(db,e.masterId).isNull())
     throw Error('missing authoritative original master definition');
   const missing=p.plan.entries.filter(e=>!state.byMaster.has(e.masterId));
   // All native operations happen synchronously at the original, actually
   // observed Member Selection game call, not the Java/network worker.
   for(const e of missing){
    // A failed constructor/append cannot be assumed rollback-safe in C++.
    // If any native mutation is attempted, a later failure permanently
    // blocks further writes in this process instead of trying again.
    nativeMutationAttempted=true;
    hydrateMissing(header,starter.character,e,p);
   }
   if(!stillCurrent(p))throw Error('account generation changed during sync');
   const final=scan(header);
   if(final.entries.length!==p.plan.expectedNativeCount)
    throw Error('native count did not match authenticated ownership');
   for(const e of p.plan.entries){
    const native=final.byMaster.get(e.masterId);
    if(!native||native.localId!==e.localId)
     throw Error('native identity absent after original factory');
    // SCOUT FIRST: accept genuine native gameplay levels as produced by the
    // original game's own constructor, result event or quest progression.
    // Kirito LV70 is an explicit baseline; already-acquired heroes may also
    // temporarily differ from Supabase Level until progression syncing ships.
    // The independent native getter/scan already bounds every Level 1..1000.
    // Do NOT write/mask levels of any already-created original UserCharacter.
   }
   const last=scan(header);
   if(last.entries.length!==p.plan.expectedNativeCount||
      last.entries.some(x=>!desired.has(x.masterId)||
       desired.get(x.masterId).localId!==x.localId))
    throw Error('complete owned native roster readback failed');
   if(!stillCurrent(p))throw Error('account changed during readback');
   completedEpoch=p.epoch;completedCount=last.entries.length;run++;
   lastSyncCaller='0x'+siteRva.toString(16);
   // Track independently original GameApi vectors: the second DummyDriver
   // pass can allocate a new vector before any new network verifier epoch.
   // A header cannot be treated as verified until ALL owned native readbacks
   // have passed synchronously.
   verifiedByNativeVectorHeader.set(headerKey,Object.freeze({
    epoch:p.epoch,k1Run:lastComplete.run,
    starterPointerKey:last.byMaster.get(STARTER).character.toString(),
    count:last.entries.length
   }));
   for(const e of p.plan.entries)lastVerifiedNativeLevels.set(e.masterId,e.level);
   // Emit an individual original protected readback for EVERY validated owned
   // row. A count-only success log could conceal Kirito remaining at Level70,
   // a lost Scout-acquired character, or an incorrect native local identity.
   // No player ID, bearer token, account code, original pointer or save data.
   for(const e of p.plan.entries){
    const row=last.byMaster.get(e.masterId);
    log('native-owned-character-readback-pass',{
     masterId:e.masterId,localId:row.localId,protectedNativeLevel:row.level,
     backendOwnedId:e.backendOwnedId,backendReferenceLevel:e.level,
     levelPolicy:'native-current-during-scout-first',
     formationRevision:p.plan.formationRevision,run
    });
   }
   if(p.source==='cached-owned-restore')
    log('cached-owned-restore-native-readback-pass',{
     authenticatedOwnedCount:p.snapshot.count,nativeOwnedCount:last.entries.length,
     cachedRestoreEpoch:p.cachedRestoreEpoch});
   log('complete-native-owned-roster-readback-pass',{
    starterNativeLevelPolicy:'preserve-original-k1-current-level',
    allExistingNativeLevelsPreserved:true,
    authenticatedStarterBackendLevel:desired.get(STARTER).level,
    authenticatedOwnedCount:p.snapshot.count,
    nativeOwnedCount:last.entries.length,
    originalKiritoMasterId:STARTER,
    kiritoProtectedNativeLevel:last.byMaster.get(STARTER).level,
    noOfflineUnownedCharacters:last.entries.length===p.snapshot.count,
    nativeCreated,levelsVerified,run,sourceGetterRva:lastSyncCaller
   });
   // Hand only bounded original native identity/Level rows to the currently
   // active Scout controller. No account UUID/code, token, pointer or save
   // bytes leave this native verifier. The controller binds requestKey/drawId
   // and the Java gateway independently rechecks before deleting its journal.
   if(offerScoutReadback(p,last)){
    const verified=verifiedByNativeVectorHeader.get(headerKey);
    verifiedByNativeVectorHeader.set(headerKey,Object.freeze({
     ...verified,scoutReadbackConsumed:true
    }));
    if(p.source==='scout-recovery')
     log('scout-recovery-native-readback-offered',{
      nativeOwnedCount:last.entries.length,recoveryEpoch:p.recoveryEpoch});
   }
  }catch(_){
   if(p)blockedEpoch=p.epoch;
   if(nativeMutationAttempted){
    partialNativeMutationRisk=true;active=false;
    log('native-partial-mutation-risk-requires-restart');
   }else log('native-owned-roster-sync-blocked');
  }finally{busy=false;}
 }
 function attach(mod){
  checkOriginal(mod);
  modBase=mod.base;
  allocator=new NativeFunction(modBase.add(RV.allocateNothrow),
    'pointer',['ulong','pointer']);
  ctor=new NativeFunction(modBase.add(RV.constructor),'void',['pointer']);
  masterInstance=new NativeFunction(modBase.add(RV.lookupInstance),'pointer',[]);
  masterLookup=new NativeFunction(modBase.add(RV.masterLookup),'pointer',['pointer','uint']);
  readMaster=new NativeFunction(modBase.add(RV.readMaster),'uint',['pointer']);
  readLevel=new NativeFunction(modBase.add(RV.readLevel),'int',['pointer']);
  setLevel=new NativeFunction(modBase.add(RV.protectedSet),'void',['pointer','int']);
  hydrate=new NativeFunction(modBase.add(RV.hydrate),'void',['pointer','pointer']);
  push=new NativeFunction(modBase.add(RV.push),'void',['pointer','pointer']);
  if(!globalThis.SAOMDNativeCodec)throw Error('native original map codec not bundled');
  codec=globalThis.SAOMDNativeCodec.create(modBase);
  // Actual original K1 Android evidence observed 0xe91590 and 0x11b4c40
  // BEFORE Member Selection 0x11ac684. Each original caller performs its
  // OWN pointer-vector read AFTER the accessor returns. Synchronizing the
  // authenticated native objects before that read avoids forcing the player
  // to open Member Selection just to make starter Kirito genuinely Level1.
  // Early callbacks are still strictly blocked unless both the original
  // v0.5a verifier and the completed K1 954/1/953 boot shape are present.
  hook=Interceptor.attach(modBase.add(RV.getter),{
   onEnter(){
    let rva=null;
    try{
     const candidate=this.returnAddress.sub(modBase).toUInt32()-4;
     if(SYNC_CALLERS.includes(candidate))rva=candidate;
    }catch(_){}
    this.ownedSite=!disposed&&!busy&&rva!==null;
    this.ownedSourceRva=rva;
   },
   onLeave(header){
    if(!this.ownedSite)return;
    // Only remember headers returned by pinned original readers on their
    // actual game thread; the Scout callback cannot guess a header/thread.
    try{
     const key=header.toString();
     if(observedScoutHeaders.has(key)||observedScoutHeaders.size<MAX_VERIFIED_HEADERS)
      observedScoutHeaders.set(key,Process.getCurrentThreadId());
    }catch(_){}
    sync(header,this.ownedSourceRva);
   }
  });
  active=true;hasNativeFactory=true;
  log('original-scout-native-factory-candidate-armed');
 }
 function armNative(){
  if(disposed||watcher)return;
  if(typeof planOwnedNativeRoster!=='function')throw Error('owned plan not bundled');
  watcher=Process.attachModuleObserver({onAdded(mod){
   if(disposed||modBase||mod.name!=='libcocos2dcpp.so')return;
   try{attach(mod);}catch(_){active=false;hasNativeFactory=false;
    log('original-native-factory-pins-unavailable');}
  }});
 }
 function armBridge(){
  if(!B||typeof B.install!=='function'||typeof validateR5Snapshot!=='function')
   throw Error('missing original owned verifier bridge');
  B.install(()=>{published=null;completedEpoch=0;},event=>{
   // Original bridge emits fixed event names only, never Java errors/tokens.
   log(event);
   if(event==='validated-original-owned-snapshot'){
    try{prepare();}catch(_){published=null;log('owned-plan-unavailable');}
   }else if(event==='owned-snapshot-blocked'){
    published=null;log('original-owned-verifier-unavailable');
   }else if(event==='original-v05a-bridge-java-class-hooks-unavailable'){
    published=null;log('original-java-bridge-unavailable');
   }
  });
 }
 function status(){return Object.freeze({source:'original-scout-constructor-chain',
  nativeFactoryPinned:hasNativeFactory,verifiedPlanReady:!!published,
  recoveryPlanReady:!!published&&published.source==='scout-recovery',
  cachedOwnedRestoreReady:!!published&&published.source==='cached-owned-restore',
  recoveryEpoch,cachedRestoreEpoch,completedEpoch,completedCount,nativeCreated,levelsVerified,lastSyncCaller,
  verifiedNativeVectorCount:verifiedByNativeVectorHeader.size,
  nativePartialMutationRisk:partialNativeMutationRisk,
  actualAndroidVerified:false,completeZipReady:false,
  nativePartyFavouriteActionsIntegrated:false});}
 function observeScoutApi(api){
  const p=published;
  if(disposed||busy||!active||partialNativeMutationRisk||!p||
     !stillCurrent(p)||
     !lastComplete||lastComplete.exactOriginalSourceShape!==true||
     lastComplete.starter!==1||!api||api.isNull())return false;
  const header=api.add(0xe0),key=header.toString();
  try{
   const state=scan(header);
   if(state.entries.length!==p.plan.expectedNativeCount)return false;
   const desired=new Map(p.plan.entries.map(e=>[e.masterId,e]));
   const starter=state.byMaster.get(STARTER);
   if(!starter||starter.localId!==1)return false;
   for(const row of state.entries){
    const expected=desired.get(row.masterId);
    if(!expected||expected.localId!==row.localId)return false;
   }
   for(const expected of p.plan.entries){
    const row=state.byMaster.get(expected.masterId);
    if(!row||row.localId!==expected.localId)return false;
   }
   if(!observedScoutHeaders.has(key)&&
      observedScoutHeaders.size>=MAX_VERIFIED_HEADERS)return false;
   observedScoutHeaders.set(key,Process.getCurrentThreadId());
   log('scout-precharge-gameapi-header-verified',{
    nativeOwnedCount:state.entries.length
   });
   return true;
  }catch(_){
   log('scout-precharge-gameapi-header-blocked');
   return false;
  }
 }
 function verifyOriginalScoutResult(api,plan){
  if(disposed||busy||!active||partialNativeMutationRisk||!plan||
     plan.scope!=='r5-original-native-scout-delivery-plan'||
     !Number.isSafeInteger(plan.expectedNativeCount)||
     plan.expectedNativeCount<1||plan.expectedNativeCount>MAX||
     !Array.isArray(plan.expectedNativeRows)||
     plan.expectedNativeRows.length!==plan.expectedNativeCount||
     !api||api.isNull()||!lastComplete||
     lastComplete.exactOriginalSourceShape!==true||
     lastComplete.starter!==1)return false;
  const header=api.add(0xe0),key=header.toString();
  if(!observedScoutHeaders.has(key)||
     observedScoutHeaders.get(key)!==Process.getCurrentThreadId())return false;
  busy=true;
  try{
   const state=scan(header);
   if(state.entries.length!==plan.expectedNativeCount){
    log('scout-original-result-native-count-pending',{
     observed:state.entries.length,expected:plan.expectedNativeCount});
    return false;
   }
   const expected=new Map();
   for(const row of plan.expectedNativeRows){
    if(!row||!safeInt(row.localId)||!Number.isSafeInteger(row.masterId)||
       row.masterId<1||row.masterId>0xffffffff||
       expected.has(row.masterId))return false;
    expected.set(row.masterId,row);
   }
   if(expected.size!==plan.expectedNativeCount)return false;
   const nativeRows=[];
   for(const row of plan.expectedNativeRows){
    const actual=state.byMaster.get(row.masterId);
    if(!actual||actual.localId!==row.localId){
     log('scout-original-result-native-identity-pending',{
      masterId:row.masterId,expectedLocalId:row.localId});
     return false;
    }
    nativeRows.push(Object.freeze({masterId:row.masterId,localId:actual.localId,
     protectedNativeLevel:actual.level}));
   }
   for(const actual of state.entries){
    const row=expected.get(actual.masterId);
    if(!row||row.localId!==actual.localId)return false;
   }
   const consumer=globalThis.SAOMDR5ScoutNativeReadbackConsumer;
   if(typeof consumer!=='function')return false;
   const accepted=consumer(Object.freeze({
    scope:'r5-original-native-owned-vector-readback',
    originalV05aVerifierPassed:true,
    authenticatedOwnedCount:plan.expectedNativeCount,
    nativeOwnedCount:state.entries.length,
    nativeRows:Object.freeze(nativeRows)
   }))===true;
   log(accepted?'scout-original-result-native-readback-offered':
    'scout-original-result-native-readback-declined',{
     nativeOwnedCount:state.entries.length});
   return accepted;
  }catch(_){
   log('scout-original-result-native-readback-blocked');
   return false;
  }finally{busy=false;}
 }
 function hydrateScoutRecovery(api,requestKey){
  const p=published;
  if(disposed||busy||!active||partialNativeMutationRisk||!p||
     p.source!=='scout-recovery'||p.requestKey!==requestKey||
     !stillCurrent(p)||!api||api.isNull())return false;
  const header=api.add(0xe0),key=header.toString();
  // Reuse the existing guarded original constructor/readback on the same
  // observed game thread, before the active Scout result listener is lost.
  // A restarted client can already contain the complete authenticated roster
  // from boot without this Scout-specific header having passed the getter.
  // Register it only after the existing full identity scan succeeds. This path
  // cannot allocate missing characters or replace an observed thread binding.
  if(!observedScoutHeaders.has(key)&&!observeScoutApi(api))return false;
  if(observedScoutHeaders.get(key)!==Process.getCurrentThreadId())return false;
  log('scout-confirmed-callback-native-hydration-enter');
  sync(header,0xded2d8);
  const verified=verifiedByNativeVectorHeader.get(key);
  const complete=stillCurrent(p)&&verified&&verified.epoch===p.epoch&&
   verified.scoutReadbackConsumed===true;
  log(complete?'scout-confirmed-callback-native-hydration-complete':
   'scout-confirmed-callback-native-hydration-pending');
  return complete===true;
 }
 function prepareScoutResultOwner(api,plan){
  if(disposed||busy||!active||partialNativeMutationRisk||!plan||
     plan.scope!=='r5-original-native-scout-delivery-plan'||
     !Number.isSafeInteger(plan.expectedNativeCount)||plan.expectedNativeCount<2||
     plan.expectedNativeCount>MAX||!Array.isArray(plan.expectedNativeRows)||
     plan.expectedNativeRows.length!==plan.expectedNativeCount||
     !Array.isArray(plan.newMasterIds)||plan.newMasterIds.length<1||
     !api||api.isNull())return false;

  // Reuse the exact authenticated recovery plan, but mark this publication as
  // PRE-RESULT only. It may construct missing UserCharacter objects with their
  // real compact local IDs so the original result screen can resolve them.
  // It MUST NOT consume/ACK the durable journal in this phase.
  publishScoutRecovery(plan);
  const recovery=published;
  if(!recovery||recovery.source!=='scout-recovery')return false;
  published=Object.freeze({...recovery,source:'scout-preresult'});
  const p=published,header=api.add(0xe0);
  log('scout-preresult-native-owner-enter',{
   expectedNativeCount:plan.expectedNativeCount,newMasterCount:plan.newMasterIds.length});
  sync(header,0xded2d8);
  if(!stillCurrent(p))return false;
  const state=scan(header);
  if(state.entries.length!==plan.expectedNativeCount)return false;
  const expected=new Map(plan.expectedNativeRows.map(row=>[row.masterId,row]));
  if(expected.size!==plan.expectedNativeCount)return false;
  for(const row of state.entries){
   const wanted=expected.get(row.masterId);
   if(!wanted||wanted.localId!==row.localId)return false;
  }
  for(const wanted of plan.expectedNativeRows){
   const row=state.byMaster.get(wanted.masterId);
   if(!row||row.localId!==wanted.localId)return false;
  }
  log('scout-preresult-native-owner-ready',{
   nativeOwnedCount:state.entries.length,newMasterCount:plan.newMasterIds.length});
  return true;
 }
 function dispose(){
  if(disposed)return;disposed=true;published=null;
  if(hook)try{hook.detach();}catch(_){}
  if(watcher)try{watcher.detach();}catch(_){}
  if(B)try{B.dispose();}catch(_){}
  hook=watcher=null;active=false;observedScoutHeaders.clear();
 }
 return Object.freeze({armNative,armBridge,publishScoutRecovery,observeScoutApi,
  verifyOriginalScoutResult,hydrateScoutRecovery,prepareScoutResultOwner,
  publishCachedOwnedProfile,status,dispose});
})();
