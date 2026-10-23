/* Authenticated development directory -> original GameApi search/join callbacks.
 * All native callbacks execute on the original render thread. No JNI or HTTP here. */
'use strict';
function coopTranslateIdentity(value,identity,direction){
 if(!identity||!['out','in'].includes(direction))return value;
 const local=identity.local_native_user_id,wire=identity.native_user_id;
 if(typeof local!=='string'||!/^[1-9][0-9]{0,19}$/.test(local)||typeof wire!=='string'||!/^[1-9][0-9]{8,9}$/.test(wire)||Number(wire)<100000000||Number(wire)>2147483647)throw Error('Invalid co-op identity');
 return value===(direction==='out'?local:wire)?(direction==='out'?wire:local):value;
}
function coopStartDecision(intent,nativeContext){
 if(!intent)return 'create';
 if(intent.failed)return 'cancel';
 if(!intent.ready)return 'wait';
 return nativeContext&&nativeContext.number===intent.number&&nativeContext.mode===0&&nativeContext.questId===intent.questId?'join':'wait';
}
function coopNativeHostModel(number,questId,nativeDifficulty,identity){
 if(typeof number!=='string'||!/^[0-9]{5}$/.test(number)||!Number.isInteger(questId)||questId<1||questId>2147483647||
    !Number.isInteger(nativeDifficulty)||nativeDifficulty<1||nativeDifficulty>255)throw Error('Invalid native host context');
 coopTranslateIdentity(identity?.local_native_user_id,identity,'out');
 const local=Number(identity?.local_native_user_id);
 if(!Number.isSafeInteger(local)||local<1)throw Error('Invalid local host identity');
 return {id:Number(number),user_id:local,room_name:'',room_key:number,status:1,quest_key:questId,
  quest_level:nativeDifficulty,assets_version:'',user_slot1:local,user_slot2:0,user_slot3:0,
  user_slot1_lock:0,user_slot2_lock:0,user_slot3_lock:0,comment:''};
}
function coopDepartureAckAllowed(v,policy){
 if(!v||v.caller!==0xca0798||v.offlineNoop!==true||v.sdkState!==15||v.gameState!==5||v.host!==1||v.mode!==1||
    v.status!==3||v.startPhase!==0||!policy?.supports(v.questId,v.nativeDifficulty,v.catalogDifficulty)||v.modelQuest!==v.questId||v.modelDifficulty!==v.nativeDifficulty||
    typeof v.number!=='string'||!/^[0-9]{5}$/.test(v.number)||v.modelId!==Number(v.number)||v.modelOwner!==v.localId||v.localId!=='1'||
    !Array.isArray(v.slots)||v.slots.length!==3||!Array.isArray(v.actors)||v.actors.length<1||v.actors.length>3)return false;
 const actors=new Set(v.actors.map(a=>a.uid)),numbers=new Set(v.actors.map(a=>a.actor));
 if(actors.size!==v.actors.length||numbers.size!==v.actors.length||!v.actors.some(a=>a.uid==='1'&&a.actor===v.localActor)||
    !v.actors.every(a=>Number.isInteger(a.actor)&&a.actor>0&&(a.uid==='1'||/^[1-9][0-9]{8,9}$/.test(a.uid)&&Number(a.uid)>=100000000&&Number(a.uid)<=2147483647)))return false;
 const present=v.slots.filter(s=>s.uid!=='0');
 return v.slots[0].uid==='1'&&present.length===actors.size&&new Set(present.map(s=>s.uid)).size===present.length&&
  present.every(s=>actors.has(s.uid)&&(s.uid==='1'||s.ready===1));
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
 const uidPatch=env.SAOMDQuestUidReadPatch;
 if(!uidPatch||uidPatch.version!==1||uidPatch.patchedSha256!=='0c64a87b3c3ac1db579145ed59e43f41a56b5f16b85e37124f28d6b5bf709676'||uidPatch.wrapperRva!==0x21c2910||uidPatch.recordRva!==40330480||!Array.isArray(uidPatch.sites)||uidPatch.sites.length!==2)throw Error('Verified co-op native UID reader required');
 const readHex=(at,n)=>Array.from(new Uint8Array(B.add(at).readByteArray(n)),x=>x.toString(16).padStart(2,'0')).join('');
 if(!/^[a-f0-9]{160,512}$/.test(uidPatch.wrapperHex)||readHex(uidPatch.wrapperRva,uidPatch.wrapperHex.length/2)!==uidPatch.wrapperHex)throw Error('Co-op native helper mismatch');
 for(let i=0;i<2;i++){const site=uidPatch.sites[i];if(site.rva!==[0xc9a274,0xc9bfa0][i]||site.patchedHex!==['a7a15494','5c9a5494'][i]||readHex(site.rva,4)!==site.patchedHex)throw Error('Co-op UID callsite mismatch');}
 const pins=[[0xde7060,0xa9bc5ff8],[0xde74e4,0xa9bd57f6],[0xde7794,0xa9bd57f6],
  [0xe2f488,0xa9bb67fa],[0xe2ef58,0xa9bb67fa],[0x13463f8,0xa9ba6ffc],
  [0x15323f0,0xa9bf7bfd],[0xdd3c48,0xa9bc5ff8],[0xde584c,0xa9bb67fa],
  [0x1346c14,0xa9bd57f6],[0xe30004,0xa9bd57f6],[0xd5e3b8,0xa9bd57f6],[0xc8a854,0xa9bd57f6],
  [0xc9becc,0xa9bd57f6],[0xc9a154,0xa9ba6ffc],[0x16ec128,0xaa0003e1],[0xdd8968,0xa9be4ff4],
  [0xde69e4,0xa9bc5ff8],[0xe2fb70,0xa9bb67fa],[0x1347988,0xa9bd57f6]];
 for(const [r,w]of pins)if(B.add(r).readU32()!==w)throw Error('Quest directory guard mismatch '+r.toString(16));
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),keep=[],hooks=[];
 const searchResult=nf(0xe2f488,'void',['pointer','pointer','pointer']);
 const parseSearch=nf(0x13463f8,'void',['pointer','pointer','pointer']);
 const joinResult=nf(0xe2ef58,'void',Array(7).fill('pointer'));
 const parseFetch=nf(0x1346c14,'void',['pointer','pointer','pointer']);
 const originalFetch=nf(0xde584c,'void',['pointer','pointer','pointer']);
 const clearNativeParty=nf(0xdd8968,'void',['pointer']);
 const parsePartyUpdate=nf(0x1347988,'void',Array(4).fill('pointer'));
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
  try{joinResult(self(api),holder,scalar(0),scalar(p?p.quest_id:0),scalar(p?p.native_difficulty:1),scalar(p?1:0),scalar(0));}
  finally{fetchParty=null;}
  if(joinIntent){joinIntent.ready=!!p;joinIntent.failed=!p;joinIntent.questId=p?p.quest_id:0;}
  if(p)env.SAOMDCoopBattleLifecycle?.resumeRequestedSession?.(api,p.quest_id,0);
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
  try{const identity=env.SAOMDMultiplayerIdentityProbe.mapping();
   if(getApi().add(0x80).readU64().toString()!==identity.local_native_user_id)throw Error('Native account drift');
   coopTranslateIdentity(identity.local_native_user_id,identity,'out');
   binding.identity=identity;
   if(!binding.localAlias){binding.localAlias=alloc(8);binding.localAlias.writeU64(env.uint64(identity.local_native_user_id));}
  }catch(_){if(!binding.identityError){binding.identityError=true;log('quest-authenticated-identity-not-ready');}return;}
  binding.waiting=false;binding.resume(decision);log(joinIntent?'quest-native-join-start-released':'quest-native-create-start-released');
 }
 function activeIdentity(owner){
  if(!binding||!binding.identity||!binding.owner.equals(owner)||!owner.readPointer().equals(B.add(0x2278718)))return null;
  return binding.identity;
 }
 // Translate only the original uint64 user-ID property writers. The original
 // scalar, saved ID, owned character IDs and room number remain untouched.
 hooks.push(env.Interceptor.attach(B.add(0xc8a854),{onEnter(args){
  const caller=this.returnAddress.sub(B).toInt32();
  const connect=caller===0xc8a370,create=caller===0xc9928c;
  const slot=[0xc9bba4,0xc9bbc0,0xc9bbdc,0xc9bbf8,0xc9bc14,0xc9bc30].includes(caller);
  if(!connect&&!create&&!slot)return;
  const owner=slot?this.context.x21:this.context.x19,identity=activeIdentity(owner);if(!identity)return;
  if(connect&&!args[1].readPointer().equals(B.add(0x1c074d9)))return;
  if(create&&!args[1].equals(B.add(0x248e3e0)))return;
  if(slot&&!Array.from({length:6},(_,i)=>B.add(0x248e3e0+i*8)).some(p=>p.equals(args[1])))return;
  const value=args[2].readU64().toString(),wire=coopTranslateIdentity(value,identity,'out');
  if(wire===value)return;
  if(!binding.wireScalar){binding.wireScalar=alloc(8);binding.wireScalar.writeU64(env.uint64(wire));}
  args[2]=binding.wireScalar;
  if(connect&&env.SAOMDCoopPeerProfiles){
   try{env.SAOMDCoopPeerProfiles.publish(args[0],identity);}
   catch(error){log('quest-public-team-publish-rejected',{reason:String(error.message).slice(0,100)});}
  }
  if(!binding.published){binding.published=true;log('quest-player-wire-identity-published',{wireId:wire});}
 }}));
 // Incoming slot UID reads use two build-time BL redirects to a verified
 // native helper. The shared Photon getter has no runtime interceptor.
 function aliasPartyRoster(owner){
  const identity=activeIdentity(owner);if(!identity)return;
  const first=owner.add(0x2d0).readPointer(),end=owner.add(0x2d8).readPointer(),length=end.sub(first).toInt32();
  if(length<0||length>16*8||length%16)return;
  const range=env.Process.findRangeByAddress(first);if(length&&(!range||!range.protection.includes('w')||first.compare(range.base)<0||first.add(length).compare(range.base.add(range.size))>0))return;
  const actor=owner.add(0x318).readU32();
  for(let i=0;i<length;i+=16){const entry=first.add(i);if(entry.add(8).readU32()!==actor)continue;
   const uid=entry.readU64().toString(),local=coopTranslateIdentity(uid,identity,'in');if(local!==uid)entry.writeU64(env.uint64(local));
  }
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
  const party=need(api.add(0xb8),8).readPointer();
  let partyStatus=null;
  if(!party.isNull())partyStatus=need(party,0x31).add(0x30).readU8();
  const data={number:number(owner.add(0x2a0)),sdkState:owner.add(8+0x1b0).readU32(),gameState:owner.add(0x298).readU8(),host:owner.add(0x321).readU8(),localActor:owner.add(0x318).readU32(),localGameId:local,mappedId:mapped,selectedSlot:owner.add(0x380).readU32(),partyModelPresent:!party.isNull(),partyStatus,actors,slots};
  data.action=owner.add(0x324).readU8();data.startPhase=owner.add(0x483).readU8();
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
   if(!prepareNativeHostRecord(owner,n,quest,native)){closeHost();return;}
   if(write('host.json',{open:true,room_number:n,quest_id:quest,difficulty:catalog,native_difficulty:native})){
    if(hostNumber!==n)log('quest-host-advertisement-prepared',{number:n,questId:quest,catalogDifficulty:catalog,nativeDifficulty:native});hostNumber=n;
   }
  }catch(_){log('quest-host-context-unavailable');}
 }
 function prepareNativeHostRecord(owner,n,quest,native){
  const identity=activeIdentity(owner);if(!identity)return false;
  const api=getApi(),slot=api.add(0xb8),existing=slot.readPointer();
  if(!existing.isNull()){
   const same=existing.add(0x20).readU32()===Number(n)&&existing.add(0x28).readU64().toString()===identity.local_native_user_id;
   if(same&&existing.add(0x30).readU8()!==1)return false;
   const accepted=same&&existing.add(0x30).readU8()===1;
   if(!accepted&&!binding.modelConflict){binding.modelConflict=true;log('quest-host-party-record-conflict');}
   return accepted;
  }
  if(binding.modelAttempted)return false;binding.modelAttempted=true;
  if(!codec)codec=env.SAOMDNativeCodec.create(B);
  let parsed=env.ptr(0);
  const receive=new env.NativeCallback((unused,value,ok)=>{if(ok.readU8()===1)parsed=value.readPointer();},'void',['pointer','pointer','pointer']);
  const callback=alloc(0x38),vt=alloc(56),closure=alloc(0x48);
  vt.add(48).writePointer(receive);callback.writePointer(vt);closure.add(0x40).writePointer(callback);
  // The original parser allocates and initializes a real Party model. Transfer
  // ownership exactly as e3013c does, without replaying its UI success event.
  try{
   codec.withMap({data:coopNativeHostModel(n,quest,native,identity)},map=>parseFetch(closure,env.ptr(0),map));
   if(parsed.isNull()||parsed.add(0x20).readU32()!==Number(n)||parsed.add(0x28).readU64().toString()!==identity.local_native_user_id||
      parsed.add(0x30).readU8()!==1||parsed.add(0xa0).readU64().toString()!==identity.local_native_user_id||!slot.readPointer().isNull())throw Error('Original host Party parser readback mismatch');
   slot.writePointer(parsed);parsed=env.ptr(0);
   log('quest-host-native-party-record-restored',{number:n,status:1});return true;
  }finally{
   // Rejected parser results must use the game's original deletion path.
   if(!parsed.isNull()){const temporary=alloc(0xc0);temporary.add(0xb8).writePointer(parsed);clearNativeParty(temporary);}
   keep.push(receive);
  }
 }
 function deferPartyStart(owner,pause,resume){pause();binding={owner,pause,resume,waiting:true,after:frame,intent:joinIntent};log('quest-native-start-deferred');}
 function profileOwnerForPeer(uid){
  if(!binding?.identity||uid===binding.identity.native_user_id||uid===binding.identity.local_native_user_id||!/^[1-9][0-9]{8,9}$/.test(uid))return null;
  const owner=binding.owner;if(owner.add(0x298).readU8()!==5||owner.add(8+0x1b0).readU32()!==15)return null;
  const first=owner.add(0x2d0).readPointer(),end=owner.add(0x2d8).readPointer(),n=end.sub(first).toInt32();
  if(n<16||n>3*16||n%16)return null;
  const range=env.Process.findRangeByAddress(first);if(!range||!range.protection.includes('r')||first.compare(range.base)<0||first.add(n).compare(range.base.add(range.size))>0)return null;
  for(let i=0;i<n;i+=16)if(first.add(i).readU64().toString()===uid&&first.add(i+8).readU32()!==owner.add(0x318).readU32())return owner;
  return null;
 }
 // Private development acknowledgement only: the original game must already
 // have admitted a ready hosted party and set status 3. No status or entry-rule
 // override. This is not a persisted server update or a verified battle start.
 hooks.push(env.Interceptor.attach(B.add(0xde69e4),{onEnter(args){
  this.departure=null;
  if(!binding?.identity||!args[0].equals(getApi()))return;
  try{
   const owner=binding.owner,party=args[0].add(0xb8).readPointer();
   if(!activeIdentity(owner)||party.isNull())return;
   const driver=args[0].add(0x10).readPointer(),method=driver.readPointer().add(0x198).readPointer();
   const caller=this.returnAddress.sub(B).toInt32(),offlineNoop=method.equals(B.add(0x12c4d30))&&method.readU32()===0xd65f03c0;
   log('quest-party-update-request',{number:number(owner.add(0x2a0)),status:party.add(0x30).readU8(),
    caller:this.returnAddress.sub(B).toString(),driverMethod:method.sub(B).toString(),offlineNoop});
   if(env.SAOMDPrivateDepartureAcknowledgement===true&&caller===0xca0798&&offlineNoop)this.departure={owner,api:args[0],party,binding,caller,offlineNoop};
  }catch(_){log('quest-party-update-request-unreadable');}
 },onLeave(){
  const request=this.departure;if(!request||request.binding!==binding||binding.departureAck)return;
  try{
   const {owner,api,party}=request;if(!activeIdentity(owner)||!api.add(0xb8).readPointer().equals(party))return;
   const first=owner.add(0x2d0).readPointer(),end=owner.add(0x2d8).readPointer(),bytes=end.sub(first).toInt32();
   if(bytes<16||bytes>48||bytes%16)return;
   const actors=[];for(let i=0;i<bytes;i+=16)actors.push({uid:first.add(i).readU64().toString(),actor:first.add(i+8).readU32()});
   const slots=Array.from({length:3},(_,i)=>{const p=owner.add(0x3b8+i*24);return {uid:p.readU64().toString(),ready:p.add(17).readU8()};});
   const state={caller:request.caller,offlineNoop:request.offlineNoop,number:number(owner.add(0x2a0)),sdkState:owner.add(8+0x1b0).readU32(),
    gameState:owner.add(0x298).readU8(),host:owner.add(0x321).readU8(),mode:owner.add(0x322).readU8(),status:party.add(0x30).readU8(),
    startPhase:owner.add(0x483).readU8(),questId:owner.add(0x334).readU32(),nativeDifficulty:owner.add(0x338).readU8(),
    modelQuest:party.add(0x80).readU32(),modelDifficulty:party.add(0x84).readU8(),modelId:party.add(0x20).readU32(),
    modelOwner:party.add(0x28).readU64().toString(),localId:api.add(0x80).readU64().toString(),localActor:owner.add(0x318).readU32(),actors,slots};
   const level=lookupLevel(api,state.questId,state.nativeDifficulty);
   if(level.isNull()||level.readU32()!==state.questId)return;state.catalogDifficulty=level.add(4).readU8();
   if(!coopDepartureAckAllowed(state,env.SAOMDCoopCatalogPolicy)){log('quest-private-departure-ack-rejected');return;}
   binding.departureAck=true;
   if(!codec)codec=env.SAOMDNativeCodec.create(B);
   const callback=alloc(0x18),vt=alloc(56),closure=alloc(0x50);
   vt.add(48).writePointer(B.add(0xe2fb70));callback.writePointer(vt);callback.add(8).writePointer(api);callback.add(0x10).writeU8(3);
   closure.add(0x40).writePointer(callback);
   log('quest-private-departure-local-ack',{number:state.number,players:actors.length,persistedServerUpdate:false,battleVerified:false});
   codec.withMap({code:0},map=>parsePartyUpdate(closure,env.ptr(0),map,scalar(0)));
  }catch(error){log('quest-private-departure-ack-failed',{reason:String(error.message).slice(0,100)});}
 }}));
 hooks.push(env.Interceptor.attach(B.add(0xe2fb70),{onEnter(args){
  if(!binding?.identity)return;
  try{if(!args[0].add(8).readPointer().equals(getApi()))return;
   log('quest-party-update-original-response',{success:args[2].readU8(),result:args[3].readU32(),error:args[4].readU32()});
  }catch(_){log('quest-party-update-response-unreadable');}
 }}));
 log('quest-directory-adapter-ready',{nativePartyUidReader:true,sharedGetterHook:false});return {partyTick,aliasPartyRoster,profileOwnerForPeer,partyRetire(owner,options){closeHost();if(binding&&binding.owner.equals(owner)){const keepNew=options?.preserveJoinIntent&&joinIntent!==binding.intent;binding=null;if(!keepNew)joinIntent=null;rosterKey=null;}},deferPartyStart,keep,hooks};
}
if(typeof module!=='undefined')module.exports={validateCoopDirectoryResult,installQuestCoopDirectory,coopStartDecision,coopTranslateIdentity,coopNativeHostModel,coopDepartureAckAllowed};
