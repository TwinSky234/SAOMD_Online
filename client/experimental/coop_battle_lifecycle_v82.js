/* Private free-event lifecycle candidate; no inventory, reward or server writes. */
'use strict';
function retainedCoopFormation(saved,now,current){
 if(!saved||!now||current?.valid===true)return null;
 if(saved.api!==now.api||saved.wire!==now.wire||saved.quest!==4202021||now.quest!==saved.quest||
    !Number.isSafeInteger(now.at)||now.at<saved.at||now.at-saved.at>900000||
    !Number.isInteger(saved.id)||saved.id<1||saved.id>4096||
    !Array.isArray(saved.members)||saved.members.length!==6||
    !Array.isArray(now.members)||now.members.length!==6||
    !saved.members.every((v,i)=>Number.isInteger(v)&&v>=0&&v<=4096&&v===now.members[i])||
    saved.members[0]===0||now.owned!==true)return null;
 return saved.id;
}
function installCoopBattleLifecycle(game,env,report){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64')throw Error('Unverified battle lifecycle image');
 const B=game.base,pins=[[0xdd8968,0xa9be4ff4],[0xc9b2c4,0xa9bd57f6],[0xc9f5e0,0xa9bc5ff8],[0xc98680,0xa9bd57f6],[0xf9275c,0xa9ba6ffc],[0xc9b38c,0xa9ba6ffc],[0x12bb54c,0x6db923e9],[0xb858e4,0xa9ba6ffc],[0xb8517c,0xa9be4ff4]];
 for(const [r,w]of pins)if(B.add(r).readU32()!==w)throw Error('Battle lifecycle native guard');
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),hooks=[];
 const api=nf(0xdce210,'pointer',[]),context=nf(0xd5c188,'pointer',[]);
 const selected=nf(0xd71a6c,'uint',['pointer']),quest=nf(0xb2c9d0,'uint',['pointer']);
 const formation=nf(0xddac2c,'pointer',['pointer','uint']),character=nf(0xdddf70,'pointer',['pointer','uint']);
 const setSelected=nf(0xb2e55c,'void',['pointer','uint']),localActor=nf(0xb8517c,'pointer',['pointer']);
 let returned=false,saved=null,partyOwner=null,actorLogs=0,wireLogs=0;
 const readable=(p,n)=>{const r=env.Process.findRangeByAddress(p);return !p.isNull()&&r&&r.protection.includes('r')&&p.compare(r.base)>=0&&p.add(n).compare(r.base.add(r.size))<=0;};
 function wire(){return B.add(0x26764f0+16).readU64().toString();}
 function members(f){if(!readable(f,0x28))return null;return Array.from({length:6},(_,i)=>f.add(0x10+i*4).readU32());}
 function owned(a,f,ids){
  if(!ids||!ids[0]||f.add(8).readU64().toString()!=='1')return false;
  return ids.every(id=>{if(!id)return true;const c=character(a,id);return readable(c,0x70)&&c.add(0x10).readU32()===id&&c.add(0x68).readU64().toString()==='1';});
 }
 hooks.push(env.Interceptor.attach(B.add(0xc9b38c),{onEnter(args){
  try{
   const owner=args[0],a=api(),ctx=context(),w=wire();returned=false;saved=null;partyOwner=null;
   if(owner.add(0x334).readU32()!==4202021||owner.add(0x483).readU8()!==3||
      owner.add(8+0x1b0).readU32()!==15||a.add(0x80).readU64().toString()!=='1'||!/^[1-9][0-9]{8,9}$/.test(w))return;
   const id=selected(ctx),f=formation(a,id),ids=members(f);if(!owned(a,f,ids))return;
   partyOwner=owner;
   saved={api:a.toString(),wire:w,quest:4202021,id,members:ids,model:a.add(0xb8).readPointer().toString(),at:Date.now()};
   report('coop-depart-formation-retained',{id,members:ids.length,backendWritten:false});
  }catch(_){saved=null;partyOwner=null;report('coop-depart-formation-capture-rejected');}
 }}));
 function recoverSelection(route){
  try{
   if(!saved)return false;
   const a=api(),ctx=context(),user=a.add(0x60).readPointer();if(!readable(user,0x94))return false;
   const current=selected(ctx),raw=user.add(0x90).readU32();
   const contextValid=!formation(a,current).isNull(),userValid=!formation(a,raw).isNull();
   if(contextValid&&userValid){report('coop-return-valid-selection-preserved',{route,current,userFormation:raw});return true;}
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
 hooks.push(env.Interceptor.attach(B.add(0xf9275c),{onEnter(){this.recovered=recoverSelection('town-return');},onLeave(){if(this.recovered){returned=true;finishReturnedSession(partyOwner);}}}));
 const clearParty=nf(0xdd8968,'void',['pointer']),setStartPhase=nf(0xc9b2c4,'void',['pointer','uchar']);
 function finishReturnedSession(owner){
  try{
   if(!returned||!saved||!partyOwner||!owner||!owner.equals(partyOwner)||wire()!==saved.wire)return false;
   const a=api();if(a.toString()!==saved.api||a.add(0x80).readU64().toString()!=='1'||
    !readable(owner,0x484)||owner.add(0x334).readU32()!==saved.quest||owner.add(0x1b8).readU32()!==1||owner.add(0x298).readU8()!==9)return false;
   const phase=owner.add(0x483).readU8();if(phase!==3&&phase!==0)return false;
   const model=a.add(0xb8).readPointer();
   if(!model.isNull()){
    if(model.toString()!==saved.model||!readable(model,0x85)||model.add(0x28).readU64().toString()!=='1'||
       model.add(0x30).readU8()!==3||model.add(0x80).readU32()!==saved.quest)return false;
    clearParty(a);if(!a.add(0xb8).readPointer().isNull())throw Error('Ended Party readback');
   }
   setStartPhase(owner,0);if(owner.add(0x483).readU8()!==0)throw Error('Phase readback');
   env.SAOMDQuestCoopDirectory?.partyRetire?.(owner);
   report('coop-return-ended-session-retired',{oldPhase:phase,partyModelCleared:!model.isNull(),backendWritten:false,inventoryChanged:false});
   returned=false;saved=null;partyOwner=null;return true;
  }catch(_){report('coop-return-ended-session-retire-rejected');return false;}
 }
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
 const packetType=nf(0xc9519c,'int',['pointer']);let readyLogs=0;
 hooks.push(env.Interceptor.attach(B.add(0xc9f5e0),{onEnter(args){
  this.readyContext=null;
  try{
   if(!saved||!partyOwner||!args[0].equals(partyOwner)||saved.wire!==wire()||saved.api!==api().toString())return;
   const ctx=context();if(!readable(ctx,0x570)||ctx.add(0x2d1).readU8()!==1||quest(ctx.add(0x1a0))!==saved.quest||
    !readable(args[1],0x28))return;
   const data=args[1].add(0x20).readPointer();if(!readable(data,16)||data.readU8()!==0)return;
   const message=data.add(8).readPointer();if(!readable(message,8)||packetType(message)!==0x43)return;
   const received=packetUid(message).toString();this.readyContext=ctx;this.received=received;
   this.translated=received===saved.wire;
   if(this.translated){
    const key=env.Memory.alloc(1),value=env.Memory.alloc(8);key.writeU8(2);value.writeU64(env.uint64('1'));
    setPacketUid(message.readPointer(),key,value);
    if(packetUid(message).toString()!=='1')throw Error('Ready identity readback');
   }
  }catch(_){this.readyContext=null;if(readyLogs++<12)report('coop-loaded-ack-rejected');}
 },onLeave(){
  if(!this.readyContext||readyLogs>=12)return;
  try{
   const keys=mapKeys(this.readyContext.add(0x558));
   const first=partyOwner.add(0x2d0).readPointer(),end=partyOwner.add(0x2d8).readPointer(),bytes=end.sub(first).toInt32();
   if(bytes<32||bytes>48||bytes%16||!readable(first,bytes))return;
   const expected=[];for(let i=0;i<bytes;i+=16)expected.push(first.add(i).readU64().toString());
   report('coop-loaded-ack-readback',{selfAlias:this.translated,readyIds:keys,expectedIds:expected,missing:expected.filter(id=>!keys.includes(id)),readinessForced:false});readyLogs++;
  }catch(_){if(readyLogs++<12)report('coop-loaded-ack-readback-unavailable');}
 }}));
 function mapKeys(root){
  const keys=[],todo=[root.readPointer()],seen=new Set();
  while(todo.length){const p=todo.pop();if(p.isNull())continue;if(!readable(p,0x30)||seen.has(p.toString())||seen.size>=12)throw Error('Actor tree bounds');
   seen.add(p.toString());keys.push(p.add(0x20).readU64().toString());todo.push(p.readPointer(),p.add(8).readPointer());}
  return keys;
 }
 function actorKeys(engine){return mapKeys(engine.add(0x220));}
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
 report('coop-battle-lifecycle-candidate-installed',{version:82,rewardDeliveryEnabled:false});return {hooks,translateBattleSender,finishReturnedSession};
}
if(typeof module!=='undefined')module.exports={retainedCoopFormation,installCoopBattleLifecycle};
