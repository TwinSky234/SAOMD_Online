/* Authenticated development directory -> original GameApi search/join callbacks.
 * All native callbacks execute on the original render thread. No JNI or HTTP here. */
'use strict';
function coopStartDecision(intent,nativeContext){
 if(!intent)return 'create';
 if(intent.failed)return 'cancel';
 if(!intent.ready)return 'wait';
 return nativeContext&&nativeContext.number===intent.number&&nativeContext.mode===0&&nativeContext.questId===intent.questId?'join':'wait';
}
function validateCoopDirectoryResult(v,nonce,action){
 if(!v||v.nonce!==nonce||v.action!==action||typeof v.ok!=='boolean')throw Error('Unmatched directory response');
 if(!v.ok)return v;
 if(v.version!==1||v.build!==555||v.scope!=='development-quest-party-directory')throw Error('Directory scope mismatch');
 const parties=action==='search'?v.parties:[v.party];
 if(!Array.isArray(parties)||parties.length>32)throw Error('Directory exceeds room bound');
 for(const p of parties){
  if(!p||typeof p.room_number!=='string'||!/^[0-9]{5}$/.test(p.room_number)||p.room_key!==p.room_number||p.party_id!==Number(p.room_number)||
   !/^[1-9][0-9]{8,9}$/.test(p.host_user_id)||Number(p.host_user_id)<100000000||Number(p.host_user_id)>2147483647||
   !Number.isSafeInteger(p.quest_id)||p.quest_id<1||p.quest_id>2147483647||
   !Number.isInteger(p.difficulty)||p.difficulty<1||p.difficulty>255||
   !Number.isInteger(p.native_difficulty)||p.native_difficulty<1||p.native_difficulty>255||
   !Number.isInteger(p.members)||p.members<1||p.members>3||p.max_players!==3||
   p.namespace!=='saomd-p44869-private-dev-v1'||p.region!=='asia'||
   typeof p.host_name!=='string'||p.host_name.length>64||!Number.isFinite(new Date(p.expires_at).getTime())||new Date(p.expires_at).getTime()<=Date.now())throw Error('Invalid live party');
 }
 return v;
}
function installQuestCoopDirectory(game,env=globalThis,report=()=>{}){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64')throw Error('Unverified quest client');
 const B=game.base,M=env.Memory,ROOT='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/quest-coop/';
 const pins=[[0xde7060,0xa9bc5ff8],[0xde74e4,0xa9bd57f6],[0xde7794,0xa9bd57f6],
  [0xe2f488,0xa9bb67fa],[0xe2ef58,0xa9bb67fa],[0x13463f8,0xa9ba6ffc],
  [0x15323f0,0xa9bf7bfd],[0xdd3c48,0xa9bc5ff8],[0xde584c,0xa9bb67fa],
  [0x1346c14,0xa9bd57f6],[0xe30004,0xa9bd57f6],[0xd5e3b8,0xa9bd57f6]];
 for(const [r,w]of pins)if(B.add(r).readU32()!==w)throw Error('Quest directory guard mismatch '+r.toString(16));
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),keep=[],hooks=[];
 const searchResult=nf(0xe2f488,'void',['pointer','pointer','pointer']);
 const parseSearch=nf(0x13463f8,'void',['pointer','pointer','pointer']);
 const joinResult=nf(0xe2ef58,'void',Array(7).fill('pointer'));
 const parseFetch=nf(0x1346c14,'void',['pointer','pointer','pointer']);
 const originalFetch=nf(0xde584c,'void',['pointer','pointer','pointer']);
 const context=nf(0xd5c188,'pointer',[]),selectLevel=nf(0xd5e3b8,'void',['pointer','pointer']);
 const selectedQuest=nf(0xb2c9d0,'uint',['pointer']);
 const getApi=nf(0xdce210,'pointer',[]),lookupLevel=nf(0xdd3c48,'pointer',['pointer','uint','uchar']);
 let sequence=0,pending=null,codec=null,lastPoll=0,lastHost=0,hostNumber=null,memberNumber=null,joinedNumber=null,logs=0;
 let binding=null,joinIntent=null,fetchParty=null,frame=0,rosterKey=null,lastRoster=0;
 const log=(event,data={})=>{if(logs++<150)report(event,data);};
 function alloc(n){const p=M.alloc(n);p.writeByteArray(new Uint8Array(n));return p;}
 function scalar(n){const p=alloc(8);p.writeU32(n);return p;}
 function text(s){if(s.length>22)throw Error('Inline room key required');const p=alloc(24);p.writeU8(s.length*2);p.add(1).writeUtf8String(s);return p;}
 function number(p){try{const b=new Uint8Array(p.readByteArray(24));const n=String.fromCharCode(...b.slice(1,6));return b[0]===10&&b[6]===0&&/^[0-9]{5}$/.test(n)?n:null;}catch(_){return null;}}
 function write(name,value){let f;try{f=new env.File(ROOT+name,'w');f.write(JSON.stringify({...value,preparedForProcess:env.Process.id,preparedAt:Date.now()}));f.flush();return true;}catch(_){return false;}finally{if(f)f.close();}}
 function read(){let f;try{f=new env.File(ROOT+'response.json','r');const raw=f.readText(131073);if(raw.length>131072)return null;const v=JSON.parse(raw),now=Date.now();
  return v.preparedForProcess===env.Process.id&&Number.isSafeInteger(v.preparedAt)&&v.preparedAt<=now&&v.validUntil>now&&v.validUntil-v.preparedAt===30000?v:null;
 }catch(_){return null;}finally{if(f)f.close();}}
 function queue(api,body){
  if(body.action==='join'){joinIntent={number:body.room_number,ready:false,failed:false};if(binding){binding.pause();binding.waiting=true;}}
  const nonce=Date.now()*100+(sequence++%100);pending={api,body,nonce,started:Date.now()};
  if(!write('request.json',{...body,nonce})){pending.failure=true;log('quest-directory-worker-not-ready');}
  log('quest-directory-request',{action:body.action,...(body.room_number?{number:body.room_number}:{})});
 }
 function self(api){const p=alloc(16);p.add(8).writePointer(api);return p;}
 function model(p){return {id:p.party_id,user_id:Number(p.host_user_id),room_name:p.host_name,room_key:p.room_key,
  status:1,quest_key:p.quest_id,quest_level:p.native_difficulty,assets_version:'',user_slot1:Number(p.host_user_id),user_slot2:0,user_slot3:0,
  user_slot1_lock:1,user_slot2_lock:0,user_slot3_lock:0,comment:''};}
 function completeSearch(api,result){
  const callback=self(api);
  if(!result.ok){const nil=alloc(8),no=scalar(0);searchResult(callback,nil,no);return;}
  if(!codec)codec=env.SAOMDNativeCodec.create(B);
  const rows=result.parties.map(model);
  const vt=alloc(56);vt.add(48).writePointer(B.add(0xe2f488));callback.writePointer(vt);
  const closure=alloc(0x48);closure.add(0x40).writePointer(callback);
  codec.withMap({data:rows},map=>parseSearch(closure,env.ptr(0),map));
  log('quest-original-search-completed',{count:rows.length});
 }
 function completeJoin(api,result){
  const p=result.ok?result.party:null,key=p?text(p.room_key):text(''),holder=alloc(8);holder.writePointer(key);
  joinedNumber=p?p.room_number:null;
  if(p){
   const level=lookupLevel(api,p.quest_id,p.native_difficulty);
   if(level.isNull()||level.readU32()!==p.quest_id||level.add(4).readU8()!==p.difficulty)throw Error('Host quest-level mismatch');
   selectLevel(context(),level);
   if(selectedQuest(context().add(0x1a0))!==p.quest_id)throw Error('Original quest selection failed');
  }
  fetchParty=p;
  try{joinResult(self(api),holder,scalar(p?p.party_id:0),scalar(p?p.quest_id:0),scalar(p?p.native_difficulty:1),scalar(p?1:0),scalar(0));}
  finally{fetchParty=null;}
  if(joinIntent){joinIntent.ready=!!p;joinIntent.failed=!p;joinIntent.questId=p?p.quest_id:0;}
  log('quest-original-join-response-completed',{success:!!p,...(p?{number:p.room_number,questId:p.quest_id,nativeDifficulty:p.native_difficulty}:{})});
 }
 function finish(result){const row=pending;pending=null;if(!row)return;
  try{if(!row.api.equals(getApi()))return;if(row.body.action==='search')completeSearch(row.api,result);else completeJoin(row.api,result);}
  catch(error){if(joinIntent)joinIntent.failed=true;log('quest-response-apply-failed',{reason:String(error.message).slice(0,120)});}
 }
 function pump(){
  if(!pending||Date.now()-lastPoll<100)return;lastPoll=Date.now();
  if(pending.failure||Date.now()-pending.started>16000){finish({ok:false});return;}
  const value=read();if(!value||value.nonce!==pending.nonce)return;
  try{finish(validateCoopDirectoryResult(value,pending.nonce,pending.body.action));}
  catch(error){log('quest-directory-response-rejected',{reason:String(error.message).slice(0,100)});finish({ok:false});}
 }
 const search=new env.NativeCallback((api,type,quest,event)=>{
  if(type<1||type>5||quest>2147483647||event>2147483647){queue(api,{action:'search',quest_id:0});pending.failure=true;return;}
  // Type 1 was traced from the original global Find Party screen. Other types
  // keep their bounded quest filter; guild/friend filtering remains unvalidated.
  queue(api,{action:'search',quest_id:quest});
 },'void',['pointer','int','uint','uint']);
 const joinNumber=new env.NativeCallback((api,id)=>{if(id<0||id>99999){queue(api,{action:'join',room_number:'00000'});pending.failure=true;return;}queue(api,{action:'join',room_number:String(id).padStart(5,'0')});},'void',['pointer','int']);
 const joinRoom=new env.NativeCallback((api,key)=>{const n=number(key);queue(api,{action:'join',room_number:n||'00000'});if(!n)pending.failure=true;},'void',['pointer','pointer']);
 keep.push(search,joinNumber,joinRoom);env.Interceptor.replace(B.add(0xde7060),search);env.Interceptor.replace(B.add(0xde74e4),joinNumber);env.Interceptor.replace(B.add(0xde7794),joinRoom);
 const fetch=new env.NativeCallback((api,key,completion)=>{
  if(!fetchParty||number(key)!==fetchParty.room_key){originalFetch(api,key,completion);return;}
  if(!codec)codec=env.SAOMDNativeCodec.create(B);
  const callback=alloc(0x48),vt=alloc(56),closure=alloc(0x48);
  vt.add(48).writePointer(B.add(0xe30004));callback.writePointer(vt);callback.add(16).writePointer(api);
  callback.add(0x40).writePointer(completion.add(0x20).readPointer());closure.add(0x40).writePointer(callback);
  codec.withMap({data:model(fetchParty)},map=>parseFetch(closure,env.ptr(0),map));
  log('quest-original-join-metadata-completed',{number:fetchParty.room_number});
 },'void',['pointer','pointer','pointer']);keep.push(fetch);env.Interceptor.replace(B.add(0xde584c),fetch);
 function releaseStart(){
  if(!binding||!binding.waiting||binding.after>=frame)return;
  const owner=binding.owner;
  const decision=coopStartDecision(joinIntent,joinIntent?{number:number(owner.add(0x2a0)),mode:owner.add(0x322).readU8(),questId:owner.add(0x334).readU32()}:null);
  if(decision==='cancel'||decision==='wait'){
   if(joinIntent&&joinIntent.ready&&!joinIntent.failed){
    if(!joinIntent.reported){joinIntent.reported=true;log('quest-join-context-not-ready');}return;
   }
   return;
  }
  binding.waiting=false;binding.resume(decision);log(joinIntent?'quest-native-join-start-released':'quest-native-create-start-released');
 }
 hooks.push(env.Interceptor.attach(B.add(0x15323f0),{onLeave(){frame++;pump();releaseStart();}}));
 function closeHost(){if(hostNumber){write('host.json',{open:false});hostNumber=null;}if(memberNumber){write('member.json',{open:false});memberNumber=null;}}
 function rosterDiagnostic(owner){
  if(Date.now()-lastRoster<500)return;lastRoster=Date.now();
  function need(p,n){const r=env.Process.findRangeByAddress(p);if(p.isNull()||!r||!r.protection.includes('r')||p.compare(r.base)<0||p.add(n).compare(r.base.add(r.size))>0)throw Error('Roster outside readable memory');return p;}
  const api=getApi(),local=need(api.add(0x80),8).readU64().toString();
  const begin=owner.add(0x2d0).readPointer(),end=owner.add(0x2d8).readPointer(),bytes=end.sub(begin).toInt32();
  if(bytes<0||bytes>16*8||bytes%16)throw Error('Party roster bounds');
  const actors=[];if(bytes)need(begin,bytes);
  for(let i=0;i<bytes;i+=16)actors.push({uid:begin.add(i).readU64().toString(),actor:begin.add(i+8).readU32()});
  const slots=[];for(let i=1;i<=3;i++){const p=owner.add(0x3a0+i*24);slots.push({slot:i,uid:p.readU64().toString(),previous:p.add(8).readU64().toString(),locked:p.add(16).readU8(),ready:p.add(17).readU8()});}
  let mapped=null;try{mapped=env.SAOMDMultiplayerIdentityProbe.mapping().native_user_id;}catch(_){}
  const data={number:number(owner.add(0x2a0)),sdkState:owner.add(8+0x1b0).readU32(),gameState:owner.add(0x298).readU8(),host:owner.add(0x321).readU8(),localActor:owner.add(0x318).readU32(),localGameId:local,mappedId:mapped,selectedSlot:owner.add(0x380).readU32(),actors,slots};
  const key=JSON.stringify(data);if(key!==rosterKey){rosterKey=key;log('quest-public-roster-diagnostic',data);}
 }
 function partyTick(owner){
  try{if(!owner.readPointer().equals(B.add(0x2278718)))return;
   rosterDiagnostic(owner);
   if(owner.add(0x298).readU8()!==5){closeHost();return;}
   if(Date.now()-lastHost<3000)return;lastHost=Date.now();
   if(owner.add(0x322).readU8()===0){const n=number(owner.add(0x2a0));if(n&&n===joinedNumber&&write('member.json',{open:true,room_number:n}))memberNumber=n;return;}
   if(owner.add(0x322).readU8()!==1){closeHost();return;}
   const n=number(owner.add(0x2a0)),quest=owner.add(0x334).readU32(),native=owner.add(0x338).readU8();
   if(!n||!quest||!native)return;const level=lookupLevel(getApi(),quest,native);if(level.isNull()||level.readU32()!==quest)return;
   const catalog=level.add(4).readU8();if(!catalog)return;
   if(write('host.json',{open:true,room_number:n,quest_id:quest,difficulty:catalog,native_difficulty:native})){
    if(hostNumber!==n)log('quest-host-advertisement-prepared',{number:n,questId:quest,catalogDifficulty:catalog,nativeDifficulty:native});hostNumber=n;
   }
  }catch(_){log('quest-host-context-unavailable');}
 }
 function deferPartyStart(owner,pause,resume){pause();binding={owner,pause,resume,waiting:true,after:frame};log('quest-native-start-deferred');}
 log('quest-directory-adapter-ready');return {partyTick,partyRetire(owner){closeHost();if(binding&&binding.owner.equals(owner)){binding=null;joinIntent=null;rosterKey=null;}},deferPartyStart,keep,hooks};
}
if(typeof module!=='undefined')module.exports={validateCoopDirectoryResult,installQuestCoopDirectory,coopStartDecision};
