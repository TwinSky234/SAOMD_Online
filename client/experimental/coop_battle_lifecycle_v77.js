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
 const B=game.base,pins=[[0xc9b38c,0xa9ba6ffc],[0x12bb54c,0x6db923e9],[0xb858e4,0xa9ba6ffc],[0xb8517c,0xa9be4ff4]];
 for(const [r,w]of pins)if(B.add(r).readU32()!==w)throw Error('Battle lifecycle native guard');
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),hooks=[];
 const api=nf(0xdce210,'pointer',[]),context=nf(0xd5c188,'pointer',[]);
 const selected=nf(0xd71a6c,'uint',['pointer']),quest=nf(0xb2c9d0,'uint',['pointer']);
 const formation=nf(0xddac2c,'pointer',['pointer','uint']),character=nf(0xdddf70,'pointer',['pointer','uint']);
 const setSelected=nf(0xb2e55c,'void',['pointer','uint']),localActor=nf(0xb8517c,'pointer',['pointer']);
 let saved=null,actorLogs=0;
 const readable=(p,n)=>{const r=env.Process.findRangeByAddress(p);return !p.isNull()&&r&&r.protection.includes('r')&&p.compare(r.base)>=0&&p.add(n).compare(r.base.add(r.size))<=0;};
 function wire(){return B.add(0x26764f0+16).readU64().toString();}
 function members(f){if(!readable(f,0x28))return null;return Array.from({length:6},(_,i)=>f.add(0x10+i*4).readU32());}
 function owned(a,f,ids){
  if(!ids||!ids[0]||f.add(8).readU64().toString()!=='1')return false;
  return ids.every(id=>{if(!id)return true;const c=character(a,id);return readable(c,0x70)&&c.add(0x10).readU32()===id&&c.add(0x68).readU64().toString()==='1';});
 }
 hooks.push(env.Interceptor.attach(B.add(0xc9b38c),{onEnter(args){
  try{
   const owner=args[0],a=api(),ctx=context(),w=wire();saved=null;
   if(owner.add(0x334).readU32()!==4202021||owner.add(0x483).readU8()!==3||
      owner.add(8+0x1b0).readU32()!==15||a.add(0x80).readU64().toString()!=='1'||!/^[1-9][0-9]{8,9}$/.test(w))return;
   const id=selected(ctx),f=formation(a,id),ids=members(f);if(!owned(a,f,ids))return;
   saved={api:a.toString(),wire:w,quest:4202021,id,members:ids,at:Date.now()};
   report('coop-depart-formation-retained',{id,members:ids.length,backendWritten:false});
  }catch(_){saved=null;report('coop-depart-formation-capture-rejected');}
 }}));
 hooks.push(env.Interceptor.attach(B.add(0x12bb54c),{onEnter(){
  try{
   if(!saved)return;
   const a=api(),ctx=context(),current=selected(ctx),existing=formation(a,current);
   if(!existing.isNull()){report('coop-result-valid-selection-preserved',{id:current});return;}
   const f=formation(a,saved.id),ids=members(f),now={api:a.toString(),wire:wire(),quest:quest(ctx.add(0x1a0)),at:Date.now(),members:ids,owned:owned(a,f,ids)};
   const id=retainedCoopFormation(saved,now,{valid:false});if(id===null)return;
   const user=a.add(0x60).readPointer();if(!readable(user,0x94))return;
   setSelected(ctx.add(0x240),id);if(selected(ctx)!==id)throw Error('Selection readback');
   user.add(0x90).writeU32(id);
   report('coop-result-formation-selection-recovered',{from:current,to:id,backendWritten:false,nativeSaveApiInvoked:false});
  }catch(_){report('coop-result-formation-recovery-rejected');}
 },onLeave(){saved=null;}}));
 function actorKeys(engine){
  const keys=[],todo=[engine.add(0x220).readPointer()],seen=new Set();
  while(todo.length){const p=todo.pop();if(p.isNull())continue;if(!readable(p,0x30)||seen.has(p.toString())||seen.size>=12)throw Error('Actor tree bounds');
   seen.add(p.toString());keys.push(p.add(0x20).readU64().toString());todo.push(p.readPointer(),p.add(8).readPointer());}
  return keys;
 }
 hooks.push(env.Interceptor.attach(B.add(0xb858e4),{onEnter(args){
  this.engine=null;if(actorLogs>=12)return;
  try{this.engine=args[0];this.uid=args[1].toString();report('coop-battle-actor-register-enter',{uid:this.uid,keys:actorKeys(this.engine)});}catch(_){this.engine=null;}
 },onLeave(){if(!this.engine)return;actorLogs++;
  try{report('coop-battle-actor-register-leave',{uid:this.uid,keys:actorKeys(this.engine),localActorPresent:!localActor(this.engine).isNull()});}catch(_){report('coop-battle-actor-readback-unavailable');}
 }}));
 report('coop-battle-lifecycle-candidate-installed',{rewardDeliveryEnabled:false});return {hooks};
}
if(typeof module!=='undefined')module.exports={retainedCoopFormation,installCoopBattleLifecycle};
