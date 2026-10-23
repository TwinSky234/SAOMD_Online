const test=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),vm=require('node:vm');
const pure=fs.readFileSync('client/r5_scout_in_game_gateway_contract.mjs','utf8')
 .replaceAll('export function ','function ');
const source=fs.readFileSync('client/r5_scout_android_transport_source.js','utf8');
const masters=[11001,12001,...Array.from({length:900},(_,i)=>20000+i)];
const id='00000000-0000-4000-8000-000000000001';
const code='SAO-'+'A'.repeat(20);
const r=(master,native,copies=1,rarity=4)=>({
 character_id:master,backend_owned_id:native,level:1,copies,rarity,
 name:'Original '+master,sprite_image:'bundled'
});
const profile=(owned=false,diamonds=100)=>({
 version:1,build:555,scope:'registered-owned-profile',complete:true,
 formation_revision:1,
 player:{id,player_code:code,diamonds,rank:1,rank_exp:0,display_name:'Test'},
 inventory:[r(11001,5,1,1),...(owned?[r(12001,9)]:[])],
 party:[{slot:1,character_id:11001,backend_owned_id:5}],
 favorite_character_id:11001
});
const originalSnapshot=p=>({
 build:555,count:p.inventory.length,originalV05aVerifierPassed:true,
 entries:p.inventory.map(x=>({
  masterId:x.character_id,backendOwnedId:x.backend_owned_id,
  authoritativeLevel:x.level,copies:x.copies
 }))
});
const makeCatalog=(name='Default Character Scout',cost=25,digest='a'.repeat(64),
 maxCount=1,elevenCost=cost*11)=>({
 version:1,build:555,scope:'registered-live-scout-catalog',
 defaultBannerId:'personal-client555',defaultClientId:555001,
 refresh:'on-every-scout-open',catalogDigest:digest,drawsEnabled:true,pilotMaxCount:maxCount,
 banners:[{clientId:555001,backendBannerId:'personal-client555',
  displayOrder:0,isDefault:true,mode:'normal',name,drawsEnabled:true,
  description:'Permanent personal character Scout',
  art:{kind:'bundled-default',key:'dream_stage_default.jpg'},
  prices:[{count:1,cost},{count:11,cost:elevenCost}],poolCount:1,totalWeight:1}],
 pool:[{characterId:12001,weight:1,rarity:4}]
});
const makeDraw=({replayedIntent=false,attempted=false}={})=>({
 scope:'r5-in-game-scout-prepared-pending-native-readback',
 catalogDigest:'a'.repeat(64),requestKey:'scout_'+'A'.repeat(24),
 before:profile(false,100),after:profile(true,75),
 replayedIntent,nativeDeliveryAttempted:attempted,
 originalVerifierRefreshAttempted:true,
 draw:{draw_id:'draw001',banner_id:'personal-client555',
  expected_catalog_digest:'a'.repeat(64),
  cost:25,balance:75,results:[{character_id:12001,
   copies:1,is_new:true,rarity:4,replace_item_id:0,replace_item_amount:0}]}
});
function make(){
 let catalog=makeCatalog(),pending=false,draw=makeDraw(),claim=true;
 let submitMode='ok';
 let verifierEpoch=1,verifierReady=true,refreshSuccessful=true,
  verifierSnapshot=originalSnapshot(profile(false));
 const called=[],asyncQueue=[],asyncResults=new Map();
 const gateway={
  preview:(_ctx)=>{called.push('preview');
   return JSON.stringify({scope:'r5-in-game-scout-preview',
    ownedProfile:profile(false),catalog,
    pendingDrawRequiresReconciliation:pending});},
  confirmedDraw:(_ctx,count,digest)=>{called.push('confirmedDraw');
   assert.ok([1,11].includes(count));
   assert.equal(count,draw.draw.results.length);assert.equal(digest,'a'.repeat(64));
   if(refreshSuccessful){
    verifierEpoch++;
    verifierSnapshot=originalSnapshot(draw.after);
   }
   return JSON.stringify(draw);},
  claimNativeDelivery:(_ctx,key)=>{called.push('claimNativeDelivery');
   assert.equal(key,'scout_'+'A'.repeat(24));return claim;},
  acknowledgeVerifiedNativeReadback:(_ctx,key,json)=>{
   called.push('acknowledgeVerifiedNativeReadback');
   assert.equal(key,'scout_'+'A'.repeat(24));
   assert.equal(JSON.parse(json).originalV05aVerifierPassed,true);
   return true;
  }
 };
 gateway.submitAsync=(_ctx,requestId,operation,count,digest,receiver)=>{
  assert.ok(['preview','draw'].includes(operation),
   'Java submitAsync accepts preview/draw; transport init must map to preview');
  called.push('submitAsync-'+operation);
  if(submitMode==='throw')throw Error('simulated Java scheduling failure');
  if(submitMode==='false')return false;
  asyncQueue.push(()=>{
   const value=operation==='preview'?gateway.preview(_ctx):
     gateway.confirmedDraw(_ctx,count,digest);
   asyncResults.set(requestId,value);
   receiver.run();
  });
  return true;
 };
 gateway.submitAckAsync=(_ctx,requestId,key,json,receiver)=>{
  called.push('submitAckAsync');
  if(submitMode==='throw')throw Error('simulated Java ACK scheduling failure');
  if(submitMode==='false')return false;
  asyncQueue.push(()=>{
   const ok=gateway.acknowledgeVerifiedNativeReadback(_ctx,key,json);
   asyncResults.set(requestId,JSON.stringify({
    scope:'r5-scout-native-ack-result',acknowledged:ok,requestKey:key
   }));
   receiver.run();
  });
  return true;
 };
 gateway.takeAsyncResult=id=>{
  called.push('takeAsyncResult');
  if(!asyncResults.has(id))throw Error('No completed queued Android worker');
  const result=asyncResults.get(id);
  asyncResults.delete(id);
  return result;
 };
 const Java={
  get available(){called.push('available');return true;},
  perform(fn){called.push('perform');fn();},
  performNow(fn){called.push('performNow');fn();},
  registerClass(spec){
   called.push('registerClass');
   assert.equal(spec.name,'org.cocos2dx.lib.SaomdR5ScoutAsyncReceiver');
   assert.equal(typeof spec.methods.run,'function');
   return {$new(){
    const receiver={scoutRequestId:{value:0}};
    receiver.run=()=>spec.methods.run.call(receiver);
    return receiver;
   }};
  },
  use(name){
   if(name==='org.cocos2dx.lib.SaomdStandaloneScoutGateway')return gateway;
   if(name==='java.lang.Runnable')return {interface:'java.lang.Runnable'};
   if(name==='org.cocos2dx.lib.Cocos2dxHelper')
    return {getActivity:()=>({kind:'actual-activity'})};
   throw Error('Unapproved Java class');
  }};
 const original={
  get armed(){return verifierReady;},
  current(){return verifierReady&&verifierSnapshot?
   {epoch:verifierEpoch,snapshot:verifierSnapshot}:null;}
 };
 const Script={nextTick(fn){called.push('nextTick');fn();}};
 const context={Java,Script,globalThis:null,SAOMDR5OriginalMasterIds:masters,
  SAOMDR5OriginalVerifierBridge:original};
 context.globalThis=context;
 vm.createContext(context);
 vm.runInContext(pure+'\n'+source,context);
 return {transport:context.SAOMDR5ScoutTransport,called,
  flushAsync(){const task=asyncQueue.shift();assert.ok(task,'missing original GL-dispatched completion');task();},
  pendingAsync(){return asyncQueue.length;},
  setCatalog(v){catalog=v;},setPending(v){pending=v;},
  setDraw(v){draw=v;},setClaim(v){claim=v;},
  setSubmitMode(v){submitMode=v;},
  setVerifierReady(v){verifierReady=v;},
  setRefreshSuccessful(v){refreshSuccessful=v;},
  setVerifierProfile(p){verifierEpoch++;verifierSnapshot=originalSnapshot(p);}
 };
}
test('actual Java gateway async read-only preview does not run HTTPS in native Scout callback',()=>{
 const m=make(),done=[];
 const id=m.transport.requestAsync('init',{},(err,value)=>done.push({err,value}));
 assert.equal(id,1);
 assert.equal(m.pendingAsync(),1);
 assert.ok(m.called.includes('available'));
 assert.ok(m.called.includes('perform'),
  'Java-capable environments keep the reviewed async Java fallback');
 assert.equal(m.called.filter(x=>x==='performNow').length,0,
  'async preview must not require performNow');
 assert.equal(m.called.some(x=>x==='preview'),false,
  'The Cocos GL/native menu callback MUST return before backend HTTPS begins');
 assert.throws(()=>m.transport.requestAsync('init',{},()=>{}),
  /Exactly one pending/);
 m.flushAsync();
 assert.equal(done.length,1);
 assert.equal(done[0].err,null);
 assert.equal(done[0].value.registeredOwnedCount,1);
 assert.equal(done[0].value.originalV05aDrawReady,true);
 assert.equal(m.transport.status().pendingAsyncOperations,0);
 assert.ok(m.called.indexOf('preview')<m.called.indexOf('takeAsyncResult'));
});
test('background operation blocks synchronous gateway races until original GL completion',()=>{
 const m=make();
 m.transport.requestAsync('init',{},()=>{});
 assert.throws(()=>m.transport.request('init'),/Background Scout operation in progress/);
 assert.equal(m.called.filter(x=>x==='preview').length,0);
 m.flushAsync();
 assert.doesNotThrow(()=>m.transport.request('init'));
});
test('failed Java async scheduling clears JS pending state without retrying or wedging Scout',()=>{
 for(const mode of ['false','throw']){
  const m=make();m.setSubmitMode(mode);
  const seen=[];
  assert.doesNotThrow(()=>m.transport.requestAsync('init',{},(err)=>seen.push(err)));
  assert.equal(seen.length,1);
  assert.ok(seen[0]&&typeof seen[0].message==='string');
  assert.equal(m.transport.status().pendingAsyncOperations,0);
  assert.equal(m.pendingAsync(),0);
  assert.equal(m.called.filter(x=>x==='preview').length,0);
  m.setSubmitMode('ok');
  assert.doesNotThrow(()=>m.transport.requestAsync('init',{},()=>{}));
  m.flushAsync();
  assert.equal(m.transport.status().pendingAsyncOperations,0);
 }
});
test('confirmed native draw queues original Java HTTPS worker then returns verified result on original GL',()=>{
 const m=make(),seen=[];
 m.transport.requestAsync('init',{},()=>{});m.flushAsync();
 m.transport.requestAsync('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'},
  (err,result)=>seen.push({err,result}));
 assert.equal(m.called.some(x=>x==='confirmedDraw'),false);
 assert.equal(m.pendingAsync(),1);
 m.flushAsync();
 assert.equal(seen.length,1);
 assert.equal(seen[0].err,null);
 assert.equal(seen[0].result.scope,'registered-scout-acquisition-reconciled');
 assert.deepEqual(JSON.parse(JSON.stringify(seen[0].result.newMasterIds)),[12001]);
 assert.equal(seen[0].result.nativeOwnedPlan[1].localId,2);
 assert.equal(m.transport.status().pendingAsyncOperations,0);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,1);
});
test('server max_count 11 permits an eleven-result draw through the same authenticated worker',()=>{
 const m=make(),seen=[];
 const catalog=makeCatalog('Scheduled Scout',25,'a'.repeat(64),11,250);
 m.setCatalog(catalog);
 const before=profile(false,1000);
 const after=profile(true,750);after.inventory[1].copies=11;
 m.setDraw({
  scope:'r5-in-game-scout-prepared-pending-native-readback',
  catalogDigest:'a'.repeat(64),requestKey:'scout_'+'A'.repeat(24),
  before,after,replayedIntent:false,nativeDeliveryAttempted:false,
  originalVerifierRefreshAttempted:true,
  draw:{draw_id:'draw011',banner_id:'personal-client555',
   expected_catalog_digest:'a'.repeat(64),cost:250,balance:750,
   results:Array.from({length:11},(_,i)=>({
    character_id:12001,copies:i+1,is_new:i===0,rarity:4,
    replace_item_id:i===0?0:2003,replace_item_amount:i===0?0:50
   }))}
 });
 m.transport.requestAsync('init',{},()=>{});m.flushAsync();
 m.transport.requestAsync('draw',{bannerId:'personal-client555',count:11,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'},
  (err,result)=>seen.push({err,result}));
 m.flushAsync();
 assert.equal(seen[0].err,null);
 assert.equal(seen[0].result.nativeResponse.data.items.length,11);
 assert.equal(seen[0].result.nativeOwnedPlan[1].localId,2);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,1);
});
test('verified native readback ACK runs on Java worker and returns on original GL without blocking caller',()=>{
 const m=make(),seen=[],key='scout_'+'A'.repeat(24);
 const receipt={scope:'original-authenticated-native-owned-readback',
  originalV05aVerifierPassed:true,sameRegisteredAccount:true,
  requestKey:key,drawId:'draw001',authenticatedOwnedCount:2,nativeOwnedCount:2,
  nativeRows:[{masterId:11001,localId:1,protectedNativeLevel:70},
   {masterId:12001,localId:2,protectedNativeLevel:70}],
  newMasterIds:[12001]};
 const token=m.transport.acknowledgeAfterOriginalNativeReadbackAsync(
  key,receipt,(err,value)=>seen.push({err,value}));
 assert.equal(token,1);
 assert.equal(m.called.includes('acknowledgeVerifiedNativeReadback'),false,
  'native getter callback must return before final authenticated ACK GET');
 assert.equal(m.transport.status().pendingAsyncOperations,1);
 m.flushAsync();
 assert.equal(seen.length,1);assert.equal(seen[0].err,null);
 assert.equal(seen[0].value,true);
 assert.equal(m.called.filter(x=>x==='acknowledgeVerifiedNativeReadback').length,1);
 assert.equal(m.transport.status().pendingAsyncOperations,0);
});
test('failed native ACK worker scheduling clears pending transport state and never retries automatically',()=>{
 const m=make(),key='scout_'+'A'.repeat(24);
 const receipt={scope:'original-authenticated-native-owned-readback',
  originalV05aVerifierPassed:true,sameRegisteredAccount:true,
  requestKey:key,drawId:'draw001'};
 m.setSubmitMode('false');
 assert.throws(()=>m.transport.acknowledgeAfterOriginalNativeReadbackAsync(
  key,receipt,()=>{}),/could not be scheduled safely/);
 assert.equal(m.transport.status().pendingAsyncOperations,0);
 assert.equal(m.pendingAsync(),0);
 assert.equal(m.called.includes('acknowledgeVerifiedNativeReadback'),false);
});
test('async default preview while rollout is off is visible but cannot enqueue a paid task',()=>{
 const m=make(),disabled=makeCatalog();
 disabled.drawsEnabled=false;disabled.pilotMaxCount=0;disabled.banners[0].drawsEnabled=false;
 m.setCatalog(disabled);
 let quote;
 m.transport.requestAsync('init',{},(_e,value)=>{quote=value;});m.flushAsync();
 assert.equal(quote.drawsEnabled,false);
 assert.equal(quote.bannerEntries[0].clientId,555001);
 assert.throws(()=>m.transport.requestAsync('draw',{
  bannerId:'personal-client555',count:1,catalogDigest:'a'.repeat(64),
  source:'original-native-character-scout-confirmed'},()=>{}),
 /No current enabled default Scout confirmation/);
 assert.equal(m.called.some(x=>x==='confirmedDraw'),false);
});
test('the initial in-game Scout menu performs restricted Java GET, not any PC bridge or draw',()=>{
 const m=make(),preview=m.transport.request('init');
 assert.equal(preview.registeredOwnedCount,1);
 assert.equal(preview.bannerEntries[0].clientId,555001);
 assert.equal(preview.bannerEntries[0].isDefault,true);
 assert.deepEqual(m.called,['performNow','preview']);
 assert.equal(m.transport.status().bearerInGumJS,false);
 assert.equal(m.transport.status().pcListenGatewayNeeded,false);
});
test('second in-game Scout opening gets renamed/priced banner solely via backend JSON',()=>{
 const m=make();m.transport.request('init');
 m.setCatalog(makeCatalog('Remotely Updated Scout',20,'b'.repeat(64)));
 const updated=m.transport.request('init');
 assert.equal(updated.bannerEntries[0].name,'Remotely Updated Scout');
 assert.equal(updated.singleCost,20);assert.equal(updated.elevenCost,220);
 assert.equal(m.transport.status().previewGeneration,2);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,0);
});
test('remote default banner rollout is read-only before enablement; no backend charge invoked',()=>{
 const m=make();const disabled=makeCatalog();disabled.drawsEnabled=false;disabled.pilotMaxCount=0;
 disabled.banners[0].drawsEnabled=false;m.setCatalog(disabled);
 const quote=m.transport.request('init');
 assert.equal(quote.bannerEntries[0].clientId,555001);
 assert.equal(quote.drawsEnabled,false);
 assert.throws(()=>m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'}));
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,0);
});
test('confirmed default single composes genuine dynamic native owner ID2 without offline roster',()=>{
 const m=make();m.transport.request('init');
 const reply=m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'});
 assert.equal(reply.scope,'registered-scout-acquisition-reconciled');
 assert.equal(reply.nativeOwnedPlan.length,2);
 assert.deepEqual(JSON.parse(JSON.stringify(reply.newMasterIds)),[12001]);
 assert.equal(reply.nativeResponse.data.items[0].user_data_id,2);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,1);
 assert.equal(m.transport.claimNativeDelivery(reply.requestKey),true);
 assert.equal(m.called.at(-1),'claimNativeDelivery');
});
test('no draw if default confirmation/digest absent or menu pending',()=>{
 const m=make();
 assert.throws(()=>m.transport.request('draw',{}));
 m.setPending(true);
 const preview=m.transport.request('init');
 assert.equal(preview.drawsEnabled,false);assert.equal(preview.pilotMaxCount,0);
 assert.throws(()=>m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'}));
 assert.equal(m.called.some(x=>x==='confirmedDraw'),false);
});
test('pending journal preserves the full authenticated menu while all new draws remain blocked',()=>{
 const m=make(),catalog=makeCatalog();
 catalog.banners[0].catalogDigest='a'.repeat(64);catalog.banners[0].pool=catalog.pool;
 catalog.banners.push({...catalog.banners[0],clientId:555002,displayOrder:1,isDefault:false,
  catalogDigest:'b'.repeat(64),scheduledSourceBannerId:'archived-verified',scheduledSourceTargetId:123,
  art:{kind:'scheduled-original',key:'123_scout_top_s.png'}});
 m.setCatalog(catalog);m.setPending(true);let result;
 m.transport.requestAsync('init',{},(error,value)=>{assert.equal(error,null);result=value;});m.flushAsync();
 assert.equal(result.bannerEntries.length,2);assert.equal(result.drawsEnabled,false);
 assert.equal(result.bannerEntries.every(b=>b.drawsEnabled===false),true);
 assert.equal(catalog.drawsEnabled,true);assert.equal(catalog.banners[1].drawsEnabled,true);
 assert.equal(m.called.some(x=>x==='confirmedDraw'||x==='claimNativeDelivery'),false);
 assert.throws(()=>m.transport.request('draw',{bannerId:'personal-client555',count:1,clientId:555002,
  catalogDigest:'b'.repeat(64),source:'original-native-character-scout-confirmed'}));
});
test('same-key recovery may attempt native event only if Java journal says no prior attempt',()=>{
 const m=make();m.transport.request('init');
 m.setDraw(makeDraw({replayedIntent:true,attempted:false}));
 const x=m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'});
 assert.equal(x.recoveredIntent,true);assert.equal(x.replayed,false);
 m.setClaim(false);
 assert.equal(m.transport.claimNativeDelivery(x.requestKey),false);
});
test('default banner displays read-only but cannot submit any paid draw before original v0.5a verification',()=>{
 const m=make();m.setVerifierReady(false);
 const catalog=m.transport.request('init');
 assert.equal(catalog.bannerEntries[0].clientId,555001);
 assert.equal(catalog.originalV05aDrawReady,false);
 assert.equal(m.transport.status().originalVerifierReady,false);
 assert.throws(()=>m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'}),
  /Original v0.5a owned verifier not ready/);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,0);
});
test('if original post-draw v0.5a success is absent, charged journal remains pending and native result is blocked',()=>{
 const m=make();m.transport.request('init');
 m.setRefreshSuccessful(false);
 assert.throws(()=>m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'}),
  /Charged Scout pending: fresh original verifier absent/);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,1);
 assert.equal(m.called.includes('claimNativeDelivery'),false);
});
test('even matching original content must have a strictly NEW authenticated original v0.5a epoch after draw',()=>{
 const m=make();m.transport.request('init');m.setVerifierProfile(profile(false));
 assert.throws(()=>m.transport.request('draw',{bannerId:'personal-client555',count:1,
  catalogDigest:'a'.repeat(64),source:'original-native-character-scout-confirmed'}),
  /Original v0.5a owned verifier not ready/);
 assert.equal(m.called.filter(x=>x==='confirmedDraw').length,0);
});
test('native readback ACK rejects unverified receipt before any Java worker is scheduled',()=>{
 const m=make(),key='scout_'+'A'.repeat(24);
 assert.throws(()=>m.transport.acknowledgeAfterOriginalNativeReadbackAsync(
  key,{originalV05aVerifierPassed:false},()=>{}),/receipt missing/);
 assert.equal(m.called.some(x=>x==='submitAckAsync'),false);
 assert.equal(m.called.some(x=>x==='acknowledgeVerifiedNativeReadback'),false);
});
test('P4.19 routes same-process ACK canonical and restart ACK by proof epoch',()=>{
 assert.ok(source.includes("recoveryMode:'same-process-deferred'"));
 assert.ok(source.includes("recoveryMode:'process-restart'"));
 assert.ok(source.includes("if(state.recoveryMode==='same-process-deferred')"));
 assert.ok(source.includes('ok=jniAcknowledgeNativeReadback('));
 assert.ok(source.includes("scope:'direct-jni-authenticated-native-owned-recovery'"));
 assert.ok(source.includes('authenticatedOwnedProofEpoch:state.proofEpoch'));
 assert.ok(source.includes('ok=jniAcknowledgeRecoveredNativeReadback('));
 assert.ok(source.includes("scope:'original-authenticated-native-owned-readback'"));
 assert.ok(source.includes('originalV05aVerifierPassed:true,sameRegisteredAccount:true'));
});


test('current menu becomes ready only after successful recovery with authenticated proof',()=>{
 const begin=source.indexOf(' function catalogAfterScoutRecovery('),end=source.indexOf(' function selectedQuote(',begin);
 const context=vm.createContext({});vm.runInContext(source.slice(begin,end),context);
 const raw={pendingDrawRequiresReconciliation:true,catalog:makeCatalog(),ownedProfile:profile(true,75)};
 for(const [done,proof] of [[false,1],[undefined,1],[true,0],[true,-1],[true,1.2]])
  assert.equal(context.catalogAfterScoutRecovery(raw,done,proof),null);
 const ready=context.catalogAfterScoutRecovery(raw,true,3);
 assert.equal(ready.pendingDrawRequiresReconciliation,false);
 assert.equal(ready.catalog,raw.catalog);assert.equal(ready.ownedProfile,raw.ownedProfile);
 assert.equal(raw.pendingDrawRequiresReconciliation,true);
});
