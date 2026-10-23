/* Preserve an explicit owned formation choice per authenticated private account.
 * No member, wallet, reward, backend or authentication mutation.
 */
'use strict';
function installLocalPartySelection(game,env,options={},report=()=>{}){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64')throw Error('Unverified party selection image');
 const B=game.base;
 for(const [r,w]of [[0xddc688,0xa9bc5ff8],[0xd71a6c,0xa9be4ff4],[0xddac2c,0xa94fa809],[0xcd30d0,0x2a1f03e2]])
  if(B.add(r).readU32()!==w)throw Error('Selection opcode mismatch');
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a);
 const api=nf(0xdce210,'pointer',[]),context=nf(0xd5c188,'pointer',[]);
 const formation=nf(0xddac2c,'pointer',['pointer','uint']),character=nf(0xdddf70,'pointer',['pointer','uint']);
 const selected=nf(0xd71a6c,'uint',['pointer']),setSelected=nf(0xb2e55c,'void',['pointer','uint']);
 const numeric=new env.NativeFunction(env.Process.getModuleByName('libsaomd_party_tick.so').getExportByName('st_identity_numeric'),'uint64',[]);
 const root='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/';
 const readable=(p,n)=>{const r=env.Process.findRangeByAddress(p);return !p.isNull()&&r&&r.protection.includes('r')&&p.compare(r.base)>=0&&p.add(n).compare(r.base.add(r.size))<=0;};
 function identity(){const w=numeric().toString();return /^[1-9][0-9]{8,9}$/.test(w)&&Number(w)>=100000000&&Number(w)<=2147483647?w:null;}
 function owned(a,id){
  if(!Number.isInteger(id)||id<1||id>4096||!readable(a,0x88)||a.add(0x80).readU64().toString()!=='1')return false;
  const f=formation(a,id);if(!readable(f,0x28)||f.readU32()!==id||f.add(8).readU64().toString()!=='1'||!f.add(0x10).readU32())return false;
  for(let i=0;i<6;i++){
   const id=f.add(0x10+i*4).readU32();if(!id)continue;
   const c=character(a,id);if(!readable(c,0x70)||c.add(0x10).readU32()!==id||c.add(0x68).readU64().toString()!=='1')return false;
  }
  return true;
 }
 function path(w){return root+'selected-party-'+w+'.json';}
 function read(w){
  let f,raw;
  try{f=new env.File(path(w),'r');}catch(_){return {missing:true};}
  try{raw=f.readText(1025);}catch(_){return null;}finally{f.close();}
  try{if(raw.length>1024)return null;const v=JSON.parse(raw);return v.version===1&&v.wire===w&&Number.isInteger(v.id)&&v.id>=1&&v.id<=4096?v:null;}catch(_){return null;}
 }
 function save(w,id){
  let f;try{f=new env.File(path(w),'w');f.write(JSON.stringify({version:1,wire:w,id}));f.flush();}finally{if(f)f.close();}
  return read(w)?.id===id;
 }
 function apply(a,id,route){
  const user=a.add(0x60).readPointer(),ctx=context();if(!readable(user,0x94)||!readable(ctx,0x248)||!owned(a,id))return false;
  const current=selected(ctx),raw=user.add(0x90).readU32();
  if(current!==id){setSelected(ctx.add(0x240),id);if(selected(ctx)!==id)throw Error('Selection readback');}
  if(raw!==id)user.add(0x90).writeU32(id);
  if(current!==id||raw!==id)report('local-party-choice-restored',{route,from:current,userFrom:raw,to:id,backendWritten:false,membersChanged:false});
  return true;
 }
 function restore(){
  try{
   const w=identity();if(!w)return false;const a=api();let v=read(w);if(!v)return false;
   if(v.missing){
    // One-time seed is an explicit user-confirmed choice, never a general default.
    const id=options.seedWire===w?options.seedId:null;
    if(!owned(a,id)||!save(w,id))return false;v={id};
    report('local-party-confirmed-choice-seeded',{id,backendWritten:false});
   }
   return apply(a,v.id,'town');
  }catch(_){report('local-party-choice-restore-rejected');return false;}
 }
 const hook=env.Interceptor.attach(B.add(0xddc688),{onEnter(args){
  this.choice=null;
  try{const a=api(),w=identity(),id=args[1].toInt32();
   // Original formation UI first sets Context+0x240, then calls this API.
   // Login/default reconstruction must never be interpreted as a user choice.
   if(this.returnAddress.equals(B.add(0xcd30d8))&&w&&args[0].equals(a)&&owned(a,id)&&selected(context())===id)this.choice={api:a,wire:w,id};
  }catch(_){}
 },onLeave(){
  const v=this.choice;if(!v)return;
  try{if(identity()!==v.wire||!api().equals(v.api)||!owned(v.api,v.id)||!save(v.wire,v.id))return;
   apply(v.api,v.id,'explicit-user-current-party');report('local-party-explicit-choice-saved',{id:v.id,backendWritten:false,membersChanged:false});
  }catch(_){report('local-party-choice-save-rejected');}
 }});
 report('local-party-selection-installed',{version:86,backendWritten:false});return {restore,hook};
}
if(typeof module!=='undefined')module.exports={installLocalPartySelection};
