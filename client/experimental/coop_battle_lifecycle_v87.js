/* Private catalog-validated lifecycle candidate; no inventory, reward or server writes. */
'use strict';
function retainedCoopFormation(saved,now,current){
 if(!saved||!now||current?.valid===true)return null;
 if(saved.api!==now.api||saved.wire!==now.wire||!Number.isInteger(saved.quest)||saved.quest<1||saved.quest>2147483647||now.quest!==saved.quest||
    !Number.isSafeInteger(now.at)||now.at<saved.at||now.at-saved.at>900000||
    !Number.isInteger(saved.id)||saved.id<1||saved.id>4096||
    !Array.isArray(saved.members)||saved.members.length!==6||
    !Array.isArray(now.members)||now.members.length!==6||
    !saved.members.every((v,i)=>Number.isInteger(v)&&v>=0&&v<=4096&&v===now.members[i])||
    saved.members[0]===0||now.owned!==true)return null;
 return saved.id;
}
function rearmEndedCoop(row,env,base,tick,report){
 if(!row||row.kind!=='party'||!row.ready||!row.requested||!tick||
    !env.SAOMDCoopBattleLifecycle?.finishReturnedSession?.(row.owner))return false;
 if(row.owner.add(0x1b8).readU32()!==1||row.owner.add(0x298).readU8()!==9||row.owner.add(0x483).readU8()!==0)
  throw Error('Ended Party rearm state changed');
 tick.retire(row.owner);
 if(tick.track(row.owner,base.add(0x2278718))!==1)throw Error('Party rearm tracking rejected');
 row.requested=false;report('ended-party-request-rearmed');return true;
}
function requestPrivateCoopResume(row,role,prepare,env,base,tick,report){
 if(!row||row.kind!=='party'||!row.ready||row.requested||!tick||![0,1].includes(role)||
  typeof prepare!=='function'||typeof env.SAOMDQuestCoopDirectory?.deferPartyStart!=='function'||
  row.owner.add(0x1b8).readU32()!==1||row.owner.add(0x298).readU8()!==9||row.owner.add(0x483).readU8()!==0)return false;
 prepare();row.requested=true;
 env.SAOMDQuestCoopDirectory.deferPartyStart(row.owner,
  ()=>{tick.retire(row.owner);if(tick.track(row.owner,base.add(0x2278718))!==1)throw Error('Reconnect tracking rejected');},
  decision=>{
   if((decision==='join'?0:decision==='create'?1:-1)!==role){report('coop-next-session-role-rejected');return;}
   report(tick.requestRole(row.owner,role)===1?'coop-next-session-frame-request-accepted':'coop-next-session-frame-request-rejected');
  });
 return true;
}
function installCoopBattleLifecycle(game,env,report){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64')throw Error('Unverified battle lifecycle image');
 const B=game.base,pins=[[0xdd3c48,0xa9bc5ff8],[0xde5110,0xa9ba6ffc],[0xc9af44,0xa9be4ff4],[0xb42dfc,0xa9bd57f6],[0xdd8968,0xa9be4ff4],[0xc9b2c4,0xa9bd57f6],[0xc98680,0xa9bd57f6],[0xf9275c,0xa9ba6ffc],[0xc9b38c,0xa9ba6ffc],[0x12bb54c,0x6db923e9],[0xb858e4,0xa9ba6ffc],[0xb8517c,0xa9be4ff4]];
 for(const [r,w]of pins)if(B.add(r).readU32()!==w)throw Error('Battle lifecycle native guard');
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),hooks=[];
 const api=nf(0xdce210,'pointer',[]),context=nf(0xd5c188,'pointer',[]);
 const lookupLevel=nf(0xdd3c48,'pointer',['pointer','uint','uchar']);
 const selected=nf(0xd71a6c,'uint',['pointer']),quest=nf(0xb2c9d0,'uint',['pointer']);
 const formation=nf(0xddac2c,'pointer',['pointer','uint']),character=nf(0xdddf70,'pointer',['pointer','uint']);
 const setSelected=nf(0xb2e55c,'void',['pointer','uint']),localActor=nf(0xb8517c,'pointer',['pointer']);
 let saved=null,partyOwner=null,endedSession=null,rearmedSession=null,actorLogs=0,wireLogs=0;
 const readable=(p,n)=>{const r=env.Process.findRangeByAddress(p);return !p.isNull()&&r&&r.protection.includes('r')&&p.compare(r.base)>=0&&p.add(n).compare(r.base.add(r.size))<=0;};
 function wire(){return B.add(0x26764f0+16).readU64().toString();}
 function members(f){if(!readable(f,0x28))return null;return Array.from({length:6},(_,i)=>f.add(0x10+i*4).readU32());}
 function owned(a,f,ids){
  if(!ids||!ids[0]||f.add(8).readU64().toString()!=='1')return false;
  return ids.every(id=>{if(!id)return true;const c=character(a,id);return readable(c,0x70)&&c.add(0x10).readU32()===id&&c.add(0x68).readU64().toString()==='1';});
 }
 hooks.push(env.Interceptor.attach(B.add(0xc9b38c),{onEnter(args){
  try{
   const owner=args[0],a=api(),ctx=context(),w=wire();saved=null;partyOwner=null;endedSession=null;rearmedSession=null;
   const selectedQuest=owner.add(0x334).readU32(),nativeLevel=owner.add(0x338).readU8();
   if(!env.SAOMDCoopCatalogPolicy?.hasQuest(selectedQuest)||owner.add(0x483).readU8()!==3||
      owner.add(8+0x1b0).readU32()!==15||a.add(0x80).readU64().toString()!=='1'||!/^[1-9][0-9]{8,9}$/.test(w))return;
   const level=lookupLevel(a,selectedQuest,nativeLevel);
   if(!readable(level,5)||level.readU32()!==selectedQuest||!env.SAOMDCoopCatalogPolicy.supports(selectedQuest,nativeLevel,level.add(4).readU8()))return;
   const id=selected(ctx),f=formation(a,id),ids=members(f);if(!owned(a,f,ids))return;
   partyOwner=owner;
   saved={api:a.toString(),wire:w,quest:selectedQuest,id,members:ids,model:a.add(0xb8).readPointer().toString(),at:Date.now()};
   report('coop-depart-formation-retained',{id,members:ids.length,backendWritten:false});
  }catch(_){saved=null;partyOwner=null;report('coop-depart-formation-capture-rejected');}
 }}));
 function recoverSelection(route){
  try{
   if(!saved)return false;
   const a=api(),ctx=context(),user=a.add(0x60).readPointer();if(!readable(user,0x94))return false;
   const current=selected(ctx),raw=user.add(0x90).readU32();
   const contextValid=!formation(a,current).isNull(),userValid=!formation(a,raw).isNull();
   if(contextValid&&userValid){
    // The result driver can repopulate UserInfo with its default formation 1.
    // Preserve the captured/current selection, only with the same owned team.
    if(current===saved.id&&raw!==current){
     const f=formation(a,current),ids=members(f);
     const now={api:a.toString(),wire:wire(),quest:quest(ctx.add(0x1a0)),at:Date.now(),members:ids,owned:owned(a,f,ids)};
     if(retainedCoopFormation(saved,now,{valid:false})===current){
      user.add(0x90).writeU32(current);
      report('coop-return-profile-selection-synchronized',{route,from:raw,to:current,backendWritten:false});
     }
    }
    report('coop-return-valid-selection-preserved',{route,current,userFormation:user.add(0x90).readU32()});return true;
   }
   // Never replace another valid selection with an earlier captured team.
   if((contextValid&&current!==saved.id)||(userValid&&raw!==saved.id)){
    report('coop-return-changed-selection-preserved',{route});return false;
   }
   const f=formation(a,saved.id),ids=members(f),now={api:a.toString(),wire:wire(),quest:quest(ctx.add(0x1a0)),at:Date.now(),members:ids,owned:owned(a,f,ids)};
   const id=retainedCoopFormation(saved,now,{valid:false});
   if(id===null){report('coop-return-formation-proof-rejected',{route,sameApi:saved.api===now.api,sameWire:saved.wire===now.wire,quest:now.quest,owned:now.owned});return false;}
   if(!contextValid){setSelected(ctx.add(0x240),id);if(selected(ctx)!==id)throw Error('Selection readback');}
   if(!userValid)user.add(0x90).writeU32(id);
   report('coop-return-formation-selection-recovered',{route,from:current,userFrom:raw,to:id,backendWritten:false,nativeSaveApiInvoked:false});
   return true;
  }catch(_){report('coop-return-formation-recovery-rejected',{route});return false;}
 }
 // Completion and Give Up converge only at the original Town initializer.
 // Retain the proof through result processing, consume after Town initializes.
 hooks.push(env.Interceptor.attach(B.add(0x12bb54c),{onEnter(){recoverSelection('result');}}));
 hooks.push(env.Interceptor.attach(B.add(0xf9275c),{onEnter(){this.recovered=recoverSelection('town-return');},onLeave(){if(this.recovered){endedSession={...saved,owner:partyOwner};saved=null;partyOwner=null;}}}));
 // Retire on an existing update/profile callback after Town fully returned.
 // Town return still consumes its formation-recovery proof exactly as V80 did.
 const clearParty=nf(0xdd8968,'void',['pointer']),setStartPhase=nf(0xc9b2c4,'void',['pointer','uchar']);
 function finishReturnedSession(owner){
  try{
   const ended=endedSession;if(!ended||!owner||!ended.owner||!owner.equals(ended.owner)||wire()!==ended.wire)return false;
   const a=api(),ctx=context();
   if(a.toString()!==ended.api||a.add(0x80).readU64().toString()!=='1'||!readable(owner,0x484)||
      owner.add(0x334).readU32()!==ended.quest||owner.add(0x1b8).readU32()!==1||
      owner.add(0x298).readU8()!==9||owner.add(0x483).readU8()!==3||
      !owner.add(0x2d0).readPointer().equals(owner.add(0x2d8).readPointer()))return false;
   for(let i=0;i<3;i++)if(owner.add(0x3b8+i*24).readU64().toString()!=='0')return false;
   const f=formation(a,ended.id),ids=members(f);
   const now={api:a.toString(),wire:wire(),quest:quest(ctx.add(0x1a0)),at:Date.now(),members:ids,owned:owned(a,f,ids)};
   if(retainedCoopFormation(ended,now,{valid:false})!==ended.id)return false;
   const model=a.add(0xb8).readPointer();
   if(!model.isNull()){
    if(model.toString()!==ended.model||!readable(model,0x85)||model.add(0x28).readU64().toString()!=='1'||
       model.add(0x30).readU8()!==3||model.add(0x80).readU32()!==ended.quest)return false;
    clearParty(a);if(!a.add(0xb8).readPointer().isNull())throw Error('Ended Party readback');
   }
   setStartPhase(owner,0);if(owner.add(0x483).readU8()!==0)throw Error('Phase readback');
   // The new join intent can already exist when this original profile request
   // runs. Retire the old binding without discarding that new destination.
   env.SAOMDQuestCoopDirectory?.partyRetire?.(owner,{preserveJoinIntent:true});
   rearmedSession=ended;endedSession=null;
   report('coop-return-ended-session-retired',{oldPhase:3,partyModelCleared:!model.isNull(),backendWritten:false,inventoryChanged:false});
   return true;
  }catch(_){report('coop-return-ended-session-retire-rejected');return false;}
 }
 const setAction=nf(0xc9af44,'void',['pointer','uchar']);
 const assignRoom=nf(0xb42dfc,'pointer',['pointer','pointer']);
 function resumeRequestedSession(requestApi,requestQuest,role){
  try{
   const ended=rearmedSession;if(!ended||![0,1].includes(role)||!env.SAOMDCoopCatalogPolicy?.hasQuest(requestQuest)||
    requestApi.toString()!==ended.api||wire()!==ended.wire||api().toString()!==ended.api||
    Date.now()<ended.at||Date.now()-ended.at>900000||typeof env.SAOMDPrivateCoopResume!=='function')return false;
   const owner=ended.owner;
   if(requestApi.add(0x80).readU64().toString()!=='1'||owner.add(0x1b8).readU32()!==1||
    owner.add(0x298).readU8()!==9||owner.add(0x483).readU8()!==0||
    !owner.add(0x2d0).readPointer().equals(owner.add(0x2d8).readPointer())||
    !requestApi.add(0xb8).readPointer().isNull())return false;
   // Join metadata must already have been applied by the original callback.
   if(role===0&&owner.add(0x322).readU8()!==0)return false;
   const accepted=env.SAOMDPrivateCoopResume(owner,role,()=>{
    if(role===1){
     owner.add(0x322).writeU8(1);
     assignRoom(owner.add(0x2a0),env.Memory.allocUtf8String(''));
    }
    // Replay the original request action, not a fake joined/ready state.
    setAction(owner,2);
   });
   if(!accepted)return false;
   rearmedSession=null;
   report('coop-next-session-request-released',{role,quest:requestQuest,backendWritten:false});return true;
  }catch(_){report('coop-next-session-request-rejected');return false;}
 }
 // The offline driver's create call has no usable asynchronous response on
 // repeat entry. Resume only a captured ended owner at the original API call.
 hooks.push(env.Interceptor.attach(B.add(0xde5110),{onEnter(args){
  this.request=null;
  if(this.returnAddress.equals(B.add(0xd9bb54)))
   this.request={api:args[0],quest:args[1].toInt32()};
 },onLeave(){if(this.request)resumeRequestedSession(this.request.api,this.request.quest,1);}}));
 // Photon payload key 2 is the sender UID (c951a4 -> c8f7f4).
 // Keep native inventory UID 1; translate only owned battle packets at send.
 const packetUid=nf(0xc951a4,'uint64',['pointer']);
 const setPacketUid=nf(0xc98680,'void',['pointer','pointer','pointer']);
 function translateBattleSender(owner,packet){
  try{
   if(!saved||!partyOwner||!owner.equals(partyOwner)||saved.wire!==wire()||saved.api!==api().toString())return;
   const ctx=context();if(!readable(ctx,0x2d2)||ctx.add(0x2d1).readU8()!==1||quest(ctx.add(0x1a0))!==saved.quest||
    partyOwner.add(0x1b8).readU32()!==15||!readable(packet,8))return;
   // Per-invocation buffers avoid cross-thread/reentrant scratch sharing.
   const view=env.Memory.alloc(8),key=env.Memory.alloc(1),value=env.Memory.alloc(8);
   view.writePointer(packet);if(packetUid(view).toString()!=='1')return;
   key.writeU8(2);value.writeU64(env.uint64(saved.wire));setPacketUid(packet,key,value);
   const confirmed=packetUid(view).toString()===saved.wire;
   if(wireLogs++<8)report('coop-battle-sender-identity-translated',{confirmed,backendWritten:false});
  }catch(_){if(wireLogs++<8)report('coop-battle-sender-identity-rejected');}
 }
 function actorKeys(engine){
  const keys=[],todo=[engine.add(0x220).readPointer()],seen=new Set();
  while(todo.length){const p=todo.pop();if(p.isNull())continue;if(!readable(p,0x30)||seen.has(p.toString())||seen.size>=12)throw Error('Actor tree bounds');
   seen.add(p.toString());keys.push(p.add(0x20).readU64().toString());todo.push(p.readPointer(),p.add(8).readPointer());}
  return keys;
 }
 function actorInfo(p){
  if(!readable(p,8))return {present:false};
  const v=p.readPointer();if(!readable(v,0x20))return {present:true,vtable:'unreadable'};
  const relative=q=>q.compare(B)>=0&&q.compare(B.add(game.size))<0?q.sub(B).toString():'outside-game';
  return {present:true,vtable:relative(v),typeMethod:relative(v.add(0x18).readPointer())};
 }
 hooks.push(env.Interceptor.attach(B.add(0xb858e4),{onEnter(args){
  this.engine=null;if(!saved||actorLogs>=48)return;
  try{
   this.engine=args[0];this.uid=args[1].toString();this.incoming=args[2];this.before=localActor(this.engine);
   this.caller=this.returnAddress.sub(B).toString();
   report('coop-battle-actor-register-enter',{uid:this.uid,caller:this.caller,keys:actorKeys(this.engine),incoming:actorInfo(this.incoming),before:actorInfo(this.before),sameAsLocal:this.incoming.equals(this.before)});
  }catch(_){this.engine=null;}
 },onLeave(){if(!this.engine)return;actorLogs++;
  try{report('coop-battle-actor-register-leave',{uid:this.uid,caller:this.caller,keys:actorKeys(this.engine),incoming:actorInfo(this.incoming),localActorPresent:!localActor(this.engine).isNull()});}catch(_){report('coop-battle-actor-readback-unavailable');}
 }}));
 report('coop-battle-lifecycle-candidate-installed',{version:87,rewardDeliveryEnabled:false});return {hooks,translateBattleSender,finishReturnedSession,resumeRequestedSession,rearmConnection:(row,tick,log)=>rearmEndedCoop(row,env,B,tick,log),requestPrivateResume:(row,role,prepare,tick,log)=>requestPrivateCoopResume(row,role,prepare,env,B,tick,log)};
}
if(typeof module!=='undefined')module.exports={retainedCoopFormation,installCoopBattleLifecycle,rearmEndedCoop,requestPrivateCoopResume};
