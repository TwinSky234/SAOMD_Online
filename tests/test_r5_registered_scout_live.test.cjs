const test=require('node:test');
const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');

const pure=fs.readFileSync('client/r5_registered_scout_delivery.mjs','utf8')
 .replaceAll('export function ','function ');
const source=fs.readFileSync('client/r5_registered_scout_live.js','utf8');

function fixture(replayed=false){
 return {
  version:1,build:555,scope:'registered-scout-acquisition-reconciled',
  requestKey:'scout_ABC12345678',drawId:'draw001',
  beforeOwnedCount:1,afterOwnedCount:2,offlineDummyDriverMergeUsed:false,
  nativeRosterActuallyHydrated:false,nativeDrawDeliveryAcknowledged:false,
  originalKiritoNativeLevelPolicy:'retain-existing-k1-level70-baseline',
  newMasterIds:[12001],replayed,
  nativeOwnedPlan:[
   {masterId:11001,localId:1,backendOwnedId:5,backendLevel:1,copies:1},
   {masterId:12001,localId:2,backendOwnedId:9,backendLevel:70,copies:1}
  ],
  nativeResponse:{data:{items:[{
   master_data_id:12001,user_data_id:2,id:2,master_character_id:12001,
   level:70,character_replace_item_id:0,item_type:1,amount:1,total:1,
   animation_rarity:4,replace_item_amount:0,is_new:true,is_evolution:false
  }],remain_resource:975}}
 };
}
function env({replayed=false,bad=false,deliveryClaim=null,asyncMode=false,asyncFail=false,ackFail=false,initialBalance=null,drawsEnabled=true}={}){
 const memory=new Map(),sent=[],transportCalls=[],nativeEvents=[],arts=[],queue=[],recoveryPlans=[],preResultOwners=[],walletUpdates=[];
 let next=10000,released=0;
 let currentCatalogPrice=25,currentCatalogName='Default Character Scout',
  currentCatalogDigest='a'.repeat(64),currentPoolCount=896;
 class P{
  constructor(n){this.n=n;}
  add(n){return new P(this.n+n);}
  sub(other){return new P(this.n-other.n);}
  toInt32(){return this.n;}
  writeS32(v){memory.set(this.n,v);}
  writeU32(v){memory.set(this.n,v);}
  writeU64(v){memory.set(this.n,v);}
  writeByteArray(){}
  writePointer(v){memory.set(this.n,v);}
  readPointer(){return memory.get(this.n)||new P(0);}
 }
 const transport={request(action,detail){
  transportCalls.push({action,detail});
  if(action==='init')return {scope:'registered-scout-readonly-preview',
   bannerId:'personal-client555',offlineRosterMerged:false,drawSubmitted:false,
   drawsEnabled,pilotMaxCount:drawsEnabled?1:0,
   singleCost:currentCatalogPrice,elevenCost:currentCatalogPrice*11,
   catalogDigest:currentCatalogDigest,
   bannerEntries:[{clientId:555001,backendBannerId:'personal-client555',
    displayOrder:0,isDefault:true,mode:'normal',name:currentCatalogName,
    description:'Permanent personal Scout',
    art:{kind:'bundled-default',key:'dream_stage_default.jpg'},
    prices:[{count:1,cost:currentCatalogPrice},{count:11,cost:currentCatalogPrice*11}],
    poolCount:currentPoolCount,totalWeight:currentPoolCount}],
   registeredOwnedCount:replayed?2:1,
   availableMasterCount:currentPoolCount,balance:initialBalance??(replayed?975:1000)};
  if(action==='draw'){
   assert.equal(detail.source,'original-native-character-scout-confirmed');
   assert.equal(detail.catalogDigest,'a'.repeat(64));
   assert.equal(detail.count,1);
   const reply=fixture(replayed);
   if(bad)reply.nativeOwnedPlan[1].localId=71;
   return reply;
  }
  throw Error('Unexpected transport action');
 }};
 transport.status=()=>({authenticatedOwnedProofEpoch:2});
 transport.beginNativeRecovery=(plan,proofEpoch,scoutApi)=>{
  recoveryPlans.push(plan);
  transportCalls.push({action:'beginNativeRecovery',key:plan.requestKey,scoutApi});
  return true;
 };
 transport.verifyOriginalResult=(plan,scoutApi)=>{
  transportCalls.push({action:'verifyOriginalResult',key:plan.requestKey,scoutApi});
  return true;
 };
 transport.deferNativeRecoveryUntilMemberSelection=(plan,proofEpoch)=>{
  recoveryPlans.push(plan);
  transportCalls.push({action:'deferNativeRecoveryUntilMemberSelection',
   key:plan.requestKey,proofEpoch});
  return true;
 };
 if(asyncMode){
  transport.requestAsync=(action,data,done)=>{
   transportCalls.push({action:'async-'+action,detail:data});
   queue.push(()=>{
    if(asyncFail){done(Error('mock worker failure'),null);return;}
    const value=transport.request(action,data);
    transportCalls.pop(); // Do not count synthetic fixture read as another network operation.
    done(null,value);
   });
   return queue.length;
  };

  transport.acknowledgeAfterOriginalNativeReadbackAsync=(key,receipt,done)=>{
   transportCalls.push({action:'async-ack',key,receipt});
   queue.push(()=>{
    if(ackFail){done(Error('mock ACK worker failure'),null);return;}
    assert.equal(receipt.scope,'original-authenticated-native-owned-readback');
    assert.equal(receipt.requestKey,key);
    assert.equal(receipt.nativeOwnedCount,2);
    done(null,true);
   });
   return queue.length;
  };
 }
 if(deliveryClaim!==null){
  transport.claimNativeDelivery=key=>{
   assert.equal(key,'scout_ABC12345678');
   transportCalls.push({action:'claimNativeDelivery',key});
   return deliveryClaim;
  };
 }
 const context={
  ptr:x=>new P(x),
  Memory:{alloc(n){let n0=next;next+=n+32;return new P(n0);},
   allocUtf8String:s=>new P(next+=s.length+8)},
  NativeFunction:function(address){
   if(address.n===0xde0810)return (api,value)=>{
    assert.equal(live.walletGate(new P(0x117c9f0)),true,'every verified wallet event must bypass the offline placeholder');
    memory.set(api.n+0x620,value);walletUpdates.push(value);
   };
   assert.equal(address.n,0xdd8f04);
   return (_unused,_name,response,success)=>nativeEvents.push({
    success,balance:memory.get(response.n+0x20),
    bannerId:memory.get(response.n+0x28)
   });
  },
  SAOMDNativeCodec:{create:()=>({})},
  SAOMDNativeScoutResult:{create:()=>({parse(items){
   assert.equal(items[0].user_data_id,2);
   const p=new P(next+=24);
   memory.set(p.n,new P(500));
   memory.set(p.n+8,new P(588));
   memory.set(p.n+16,new P(600));
   return {vector:p,dispose(){released++;}};
  }})},
  SAOMDScoutArtFix:{install:()=>({begin(m){arts.push([...m]);},dispose(){}})},
  SAOMDR5OwnedNativeHydrator:{
   observeScoutApi(){return true;},
   prepareScoutResultOwner(api,plan){
    preResultOwners.push({api:api.n,expectedNativeCount:plan.expectedNativeCount,
     newMasterIds:[...plan.newMasterIds],nativeEventsBefore:nativeEvents.length});
    return true;
   }
  },
  send(e){sent.push(e);},console
 };
 context.globalThis=context;
 vm.createContext(context);
 vm.runInContext(pure+'\n'+source,context);
 const live=context.SAOMDScoutLive.create(new P(0),null,transport),api=new P(1000);
 return {live,api,memory,sent,transportCalls,nativeEvents,arts,recoveryPlans,preResultOwners,walletUpdates,
  flush(){const task=queue.shift();assert.ok(task,'expected queued original GL completion');task();},
  rearmPresentation(plan){
   return context.SAOMDR5ScoutRecoveryPresentationArm(plan);
  },
  present(key){
   return context.SAOMDR5ScoutPresentationConsumer({
    requestKey:key,source:'test-durable-ack'
   });
  },
  nativeReadback(rows=[
   {masterId:11001,localId:1,protectedNativeLevel:70},
   {masterId:12001,localId:2,protectedNativeLevel:70}
  ]){
   return context.SAOMDR5ScoutNativeReadbackConsumer({
    scope:'r5-original-native-owned-vector-readback',
    originalV05aVerifierPassed:true,authenticatedOwnedCount:2,
    nativeOwnedCount:rows.length,nativeRows:rows
   });
  },
  setCatalog({price,name,digest,poolCount}={}){
   if(price!==undefined)currentCatalogPrice=price;
   if(name!==undefined)currentCatalogName=name;
   if(digest!==undefined)currentCatalogDigest=digest;
   if(poolCount!==undefined)currentPoolCount=poolCount;
  },
  get released(){return released;}};
}

test('real in-game default Scout loads via background Java worker and original GL callback only',()=>{
 const m=env({asyncMode:true,deliveryClaim:true});
 const errors=[];
 const token=m.live.refreshAsync(m.api,(err)=>errors.push(err||null));
 assert.equal(token,1);
 assert.equal(m.live.canDraw(555001),false);
 assert.equal(m.transportCalls[0].action,'async-init');
 assert.equal(m.nativeEvents.length,0);
 m.flush();
 assert.equal(errors.length,1);assert.equal(errors[0],null);
 assert.equal(m.live.canDraw(555001),true);
 assert.equal(m.live.bannerEntries()[0].info.id,555001);
 assert.equal(m.transportCalls.length,1);
});

test('P4.14 async single runs original result event then defers compact recovery',()=>{
 const m=env({asyncMode:true,deliveryClaim:true});
 m.live.refreshAsync(m.api,()=>{});m.flush();
 const outcomes=[];
 m.live.runAsync(m.api,555001,1,2,0,0,0,(err,p)=>outcomes.push({err,p}));
 assert.equal(m.nativeEvents.length,0,'must not touch C++ native result before background HTTPS');
 assert.deepEqual(m.transportCalls.map(x=>x.action),['async-init','async-draw']);
 m.flush();
 assert.equal(m.nativeEvents.length,1,'original native result event is the first native delivery');
 assert.equal(m.recoveryPlans.length,1,'post-Scout recovery plan is retained for later Member Selection');
 assert.equal(m.transportCalls.at(-1).action,'deferNativeRecoveryUntilMemberSelection');
 assert.equal(outcomes.length,1);assert.equal(outcomes[0].err,null);
 assert.equal(outcomes[0].p.expectedNativeCount,2);
 assert.equal(m.live.canDraw(555001),false);
 assert.equal(m.sent.at(-1).event,'scout-r514-async-original-result-finished-recovery-deferred');
 assert.ok(m.sent.some(x=>x.event==='scout-r513-original-result-identities-preserved'&&
  x.noAnimationAlias===true));
});
test('P4.14 recovery ACK clears pending controller state without replaying original event',()=>{
 const m=env({asyncMode:true,deliveryClaim:true});
 m.live.refreshAsync(m.api,()=>{});m.flush();
 m.live.runAsync(m.api,555001,1,2,0,0,0,()=>{});m.flush();
 assert.equal(m.live.status().pendingPresentation,false);
 assert.equal(m.nativeEvents.length,1);
 assert.equal(m.present('scout_ABC12345678'),true);
 assert.equal(m.nativeEvents.length,1,'durable ACK path cannot replay the original event');
 assert.equal(m.live.status().pendingRequestKey,null);
 assert.equal(m.sent.at(-1).event,'scout-r514-postscene-recovery-ack-observed');
});
test('verified native owned vector schedules ONE background Java ACK then clears pending Scout journal state',()=>{
 const m=env({asyncMode:true,deliveryClaim:true});
 m.live.refreshAsync(m.api,()=>{});m.flush();
 m.live.runAsync(m.api,555001,1,2,0,0,0,()=>{});m.flush();
 assert.equal(m.live.status().pendingRequestKey,'scout_ABC12345678');
 assert.equal(m.live.status().nativePersistenceVerified,false);
 assert.equal(m.nativeReadback(),true);
 assert.equal(m.live.status().ackInFlight,true);
 assert.equal(m.live.status().ackAttempted,true);
 assert.equal(m.transportCalls.at(-1).action,'async-ack');
 assert.equal(m.live.status().nativePersistenceVerified,false);
 m.flush();
 assert.equal(m.live.status().ackInFlight,false);
 assert.equal(m.live.status().nativePersistenceVerified,true);
 assert.equal(m.live.status().pendingRequestKey,null);
 assert.equal(m.nativeEvents.length,1,'durable ACK must not emit a second original result event');
 assert.equal(m.sent.at(-1).event,'scout-r5-native-owned-readback-acknowledged');
});
test('failed background ACK keeps same durable request pending and native readback never auto-retries',()=>{
 const m=env({asyncMode:true,deliveryClaim:true,ackFail:true});
 m.live.refreshAsync(m.api,()=>{});m.flush();
 m.live.runAsync(m.api,555001,1,2,0,0,0,()=>{});m.flush();
 assert.equal(m.nativeReadback(),true);m.flush();
 assert.equal(m.live.status().nativePersistenceVerified,false);
 assert.equal(m.live.status().pendingRequestKey,'scout_ABC12345678');
 assert.equal(m.live.status().ackAttempted,true);
 assert.equal(m.sent.at(-1).event,'scout-r5-native-owned-readback-ack-pending');
 const before=m.transportCalls.filter(x=>x.action==='async-ack').length;
 assert.equal(m.nativeReadback(),false);
 assert.equal(m.transportCalls.filter(x=>x.action==='async-ack').length,before);
});
test('worker result error and previously attempted native event never automatically trigger another draw/append',()=>{
 const failed=env({asyncMode:true,asyncFail:true,deliveryClaim:true});
 const messages=[];
 failed.live.refreshAsync(failed.api,(err)=>messages.push(err));
 failed.flush();
 assert.equal(messages.length,1);
 assert.equal(typeof messages[0].message,'string');
 assert.equal(failed.nativeEvents.length,0);
 const blocked=env({asyncMode:true,deliveryClaim:false});
 blocked.live.refreshAsync(blocked.api,()=>{});blocked.flush();
 blocked.live.runAsync(blocked.api,555001,1,2,0,0,0,()=>{});
 blocked.flush();
 assert.equal(blocked.nativeEvents.length,0);
 assert.ok(blocked.sent.some(x=>x.event==='scout-r5-async-native-claim-unavailable-reconcile-only'));
 assert.equal(blocked.transportCalls.filter(x=>x.action==='async-draw').length,1);
});
test('registered Scout footer initializes from backend-only profile, never from offline 952',()=>{
 const m=env();
 assert.equal(m.live.canDraw(555001),false);
 const result=m.live.refresh(m.api);
 assert.equal(result.registeredOwnedCount,1);
 assert.equal(m.live.canDraw(555001),true);
 assert.equal(m.memory.get(1000+0x620),1000);
 assert.equal(m.transportCalls.length,1);
 assert.equal(m.transportCalls[0].action,'init');
 assert.equal(m.transportCalls[0].detail.capture,undefined);
 assert.deepEqual(JSON.parse(JSON.stringify(m.live.decorateHistorical([{}]))),[]);
 assert.equal(m.sent[0].offlineRosterMerged,false);
});
test('each in-game Scout opening builds original banner name/price from authenticated catalog',()=>{
 const m=env();
 m.live.refresh(m.api);
 const display=m.live.bannerEntries();
 assert.equal(display.length,1);
 assert.equal(display[0].info.id,555001);
 assert.equal(display[0].info.name,'Default Character Scout');
 assert.deepEqual(JSON.parse(JSON.stringify(display[0].price_list.map(x=>
  [x.count_type,x.price]))),[[1,25],[2,275]]);
 assert.equal(m.sent[0].defaultFirst,true);
 assert.equal(m.sent[0].catalogDigest,'a'.repeat(64));
});

test('reopening Scout reflects changed server banner title/price/pool with zero APK writes or draw',()=>{
 const m=env();
 m.live.refresh(m.api);
 const original=m.live.bannerEntries()[0];
 m.setCatalog({price:20,name:'Supabase Updated Default Scout',
  digest:'b'.repeat(64),poolCount:30});
 m.live.refresh(m.api);
 const next=m.live.bannerEntries()[0];
 assert.equal(original.info.name,'Default Character Scout');
 assert.equal(next.info.name,'Supabase Updated Default Scout');
 assert.deepEqual(JSON.parse(JSON.stringify(next.price_list.map(v=>v.price))),[20,220]);
 assert.equal(m.sent.at(-1).catalogDigest,'b'.repeat(64));
 assert.equal(m.sent.at(-1).originalMasterPoolCount,30);
 assert.deepEqual(m.transportCalls.map(e=>e.action),['init','init']);
 assert.equal(m.nativeEvents.length,0);
});

test('P4.14 in-game confirmed single routes original result first then defers recovery',()=>{
 const m=env();m.live.refresh(m.api);
 const result=m.live.run(m.api,555001,1,2,0,0,0);
 assert.equal(result.expectedNativeCount,2);
 assert.deepEqual(JSON.parse(JSON.stringify(result.newMasterIds)),[12001]);
 assert.deepEqual(m.transportCalls.map(x=>x.action),
  ['init','draw','deferNativeRecoveryUntilMemberSelection']);
 assert.equal(m.nativeEvents.length,1);
 assert.equal(m.recoveryPlans.length,1);
 assert.equal(m.memory.get(1000+0x620),975);
 assert.equal(m.live.status().ready,false);
 assert.equal(m.live.status().nativePersistenceVerified,false);
 assert.equal(m.sent.at(-1).event,'scout-r514-original-result-finished-recovery-deferred');
 assert.ok(!m.transportCalls.some(x=>x.action==='ack'));
});
test('P4.17 constructs the genuine new native owner before original result event',()=>{
 const m=env({deliveryClaim:true});
 m.live.refresh(m.api);
 m.live.run(m.api,555001,1,2,0,0,0);
 assert.equal(m.preResultOwners.length,1);
 assert.equal(m.preResultOwners[0].expectedNativeCount,2);
 assert.deepEqual(m.preResultOwners[0].newMasterIds,[12001]);
 assert.equal(m.preResultOwners[0].nativeEventsBefore,0,
  'new UserCharacter must exist before drawLotteryEventName runs');
 assert.equal(m.nativeEvents.length,1);
 assert.ok(m.sent.some(x=>x.event==='scout-r517-preresult-native-owner-ready'));
});
test('one-time Java native delivery claim is persisted before original result event and deferred recovery',()=>{
 const m=env({deliveryClaim:true});
 m.live.refresh(m.api);
 m.live.run(m.api,555001,1,2,0,0,0);
 assert.deepEqual(m.transportCalls.map(x=>x.action),
  ['init','draw','claimNativeDelivery','deferNativeRecoveryUntilMemberSelection']);
 assert.equal(m.nativeEvents.length,1);
 assert.equal(m.recoveryPlans.length,1);
});
test('already claimed in-game native event suppresses duplicate append and keeps reconciliation pending',()=>{
 const m=env({deliveryClaim:false});
 m.live.refresh(m.api);
 const pending=m.live.run(m.api,555001,1,2,0,0,0);
 assert.equal(pending.expectedNativeCount,2);
 assert.equal(m.nativeEvents.length,0);
 assert.equal(m.sent.at(-1).secondNativeEventSuppressed,true);
 assert.equal(m.live.status().ready,false);
 assert.ok(!m.transportCalls.some(x=>x.action==='ack'));
});

test('a pending replay NEVER emits original Scout event twice',()=>{
 const m=env({replayed:true});m.live.refresh(m.api);
 const result=m.live.run(m.api,555001,1,2,0,0,0);
 assert.equal(result.expectedNativeCount,2);
 assert.equal(m.nativeEvents.length,0);
 assert.equal(m.live.status().ready,false);
 assert.equal(m.sent.at(-1).nativeAnimationReplayed,false);
 assert.equal(m.sent.at(-1).additionalDrawSubmitted,false);
});
test('without registered preview or wrong native route no draw request is sent',()=>{
 const m=env();
 assert.throws(()=>m.live.run(m.api,555001,1,2,0,0,0));
 assert.equal(m.transportCalls.length,0);
 m.live.refresh(m.api);
 assert.throws(()=>m.live.run(m.api,555001,1,4,0,0,0));
 assert.equal(m.transportCalls.length,1);
});
test('forged native ID rejects prior to result event and never acknowledges',()=>{
 const m=env({bad:true});m.live.refresh(m.api);
 assert.throws(()=>m.live.run(m.api,555001,1,2,0,0,0),
  /journal\/profile reconciliation/);
 assert.equal(m.nativeEvents.length,0);
 assert.equal(m.sent.at(-1).sameRequestKeyMustBeRecovered,true);
 assert.equal(m.sent.at(-1).drawMayBeDurablyCommitted,true);
 assert.ok(!m.transportCalls.some(x=>x.action==='ack'));
});


test('P4.14 async and synchronous fresh draws never require Scout GameApi header verification',()=>{
 for(const asyncMode of [false,true]){
  const m=env({asyncMode,deliveryClaim:true});
  if(asyncMode){
   m.live.refreshAsync(m.api,()=>{});m.flush();
   m.live.runAsync(m.api,555001,1,2,0,0,0,()=>{});m.flush();
  }else{
   m.live.refresh(m.api);m.live.run(m.api,555001,1,2,0,0,0);
  }
  assert.equal(m.transportCalls.some(x=>x.action==='verifyOriginalResult'),false);
  assert.equal(m.transportCalls.some(x=>x.action==='deferNativeRecoveryUntilMemberSelection'),true);
  assert.equal(m.nativeEvents.length,1);
  assert.equal(m.live.status().pendingPresentation,false);
  assert.ok(m.sent.some(x=>x.event==='scout-r514-precharge-authenticated-proof-only'));
 }
});


test('zero-balance preview publishes the original wallet update without a draw',()=>{
 const m=env({asyncMode:true,initialBalance:0});
 m.live.refreshAsync(m.api,()=>{});m.flush();
 assert.deepEqual(m.walletUpdates,[0]);
 assert.equal(m.memory.get(m.api.n+0x620),0);
 assert.equal(m.nativeEvents.length,0);
 assert.equal(m.transportCalls.filter(x=>x.action.includes('draw')).length,0);
});

test('verified wallet remains accurate when paid draws are disabled',()=>{
 const m=env({asyncMode:true,initialBalance:0,drawsEnabled:false});
 assert.equal(m.live.walletGate(m.api.add(0x117c9f0-1000)),false);
 m.live.refreshAsync(m.api,()=>{});m.flush();
 assert.equal(m.live.walletGate(m.api.add(0x117c9f0-1000)),true);
 assert.equal(m.live.walletGate(m.api.add(123)),false);
 assert.equal(m.live.canDraw(555001),false);
 assert.deepEqual(m.walletUpdates,[0]);
 assert.throws(()=>m.live.run(m.api,555001,1,2,0,0,0));
 assert.equal(m.transportCalls.length,1);
 m.live.dispose();
 assert.equal(m.live.walletGate(m.api.add(0x117c9f0-1000)),false);
});
