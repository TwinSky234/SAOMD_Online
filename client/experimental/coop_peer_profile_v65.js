/* Experimental candidate: original online profile parser, private-room metadata.
 * Explicitly enabled by the guarded quest candidate builder.
 * No auth material, inventory mutation, rewards or battle overrides. */
'use strict';
function validateCoopPeerTeam(value){
 if(!value||value.version!==1||typeof value.uid!=='string'||!/^[1-9][0-9]{8,9}$/.test(value.uid)||Number(value.uid)<100000000||Number(value.uid)>2147483647||
    !Array.isArray(value.characters)||value.characters.length!==3||!value.characters[0])throw Error('Invalid co-op peer team');
 const ids=new Set();
 const characters=value.characters.map(c=>{
  if(c===null)return null;
  if(!c||!Number.isInteger(c.id)||c.id<1||c.id>4096||!Number.isInteger(c.masterId)||c.masterId<1||c.masterId>0xffffffff||
     !Number.isInteger(c.level)||c.level<1||c.level>1000||ids.has(c.id))throw Error('Invalid co-op peer character');
  ids.add(c.id);return Object.freeze({id:c.id,masterId:c.masterId,level:c.level});
 });
 return Object.freeze({version:1,uid:value.uid,characters:Object.freeze(characters)});
}
function coopOnlineProfile(team){
 team=validateCoopPeerTeam(team);
 const character=c=>({id:c.id,user_id:Number(team.uid),master_character_id:c.masterId,level:c.level});
 return {info:{id:Number(team.uid)},character:character(team.characters[0]),equipment:[],
  sub_character:team.characters.slice(1).flatMap((c,i)=>c?[{slot_id:i+2,character:character(c),equipment:[]}]:[])};
}
function chooseTownFormationRecovery(localId,currentId,formations,characters,recoveryId=null){
 if(localId!=='1'||!Array.isArray(formations)||!Array.isArray(characters))return null;
 for(const id of [...new Set([currentId,recoveryId])]){
  if(!Number.isInteger(id)||id<1||id>4096)continue;
  const matches=formations.filter(f=>f.id===id&&f.owner===localId);
  if(matches.length!==1)continue;
  const leader=matches[0].leader;
  if(Number.isInteger(leader)&&leader>0&&characters.filter(c=>c.id===leader&&c.owner===localId).length===1)return id;
 }
 return null;
}
function installCoopPeerProfiles(game,env,coop,report=()=>{}){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64')throw Error('Unverified co-op profile image');
 const B=game.base;
 // These functions are called, never intercepted. In particular Object::getData
 // remains untouched. The large offline driver is the sole new interceptor.
 const pins=[[0x12c0514,0xa9ba6ffc],[0x134973c,0xa9ba6ffc],[0x1596498,0xf9406ab4],
  [0x15a44ec,0x9100a000],[0x16ec128,0xaa0003e1],[0xe835a8,0xa9bd57f6]];
 for(const [r,w]of pins)if(B.add(r).readU32()!==w)throw Error('Co-op profile native guard '+r.toString(16));
 const nf=(r,t,a)=>new env.NativeFunction(B.add(r),t,a),M=env.Memory,keep=[];
 const readMaster=nf(0xb2c9d0,'uint',['pointer']),readLevel=nf(0xb2d224,'int',['pointer']);
 const master=nf(0xba2194,'pointer',[]),masterLookup=nf(0xb31cf4,'pointer',['pointer','uint']);
 const selectedFormation=nf(0xd71a6c,'uint',['pointer']),formation=nf(0xddac2c,'pointer',['pointer','uint']);
 const context=nf(0xd5c188,'pointer',[]),api=nf(0xdce210,'pointer',[]);
 const player=nf(0x159fa44,'pointer',['pointer','int']);
 const properties=nf(0x15a44ec,'pointer',['pointer']),get=nf(0x16e4f08,'pointer',['pointer','pointer']);
 const type=nf(0x16ec190,'uchar',['pointer']),dimensions=nf(0x16ec1dc,'uchar',['pointer']),data=nf(0x16ec128,'pointer',['pointer']);
 const stringCtor=nf(0x16eb394,'void',['pointer','pointer']),objectCtor=nf(0x16ed650,'void',['pointer','pointer','uchar','uchar','bool']);
 const write=nf(0xc8a854,'void',['pointer','pointer','pointer']),parse=nf(0x134973c,'void',['pointer','pointer','pointer']);
 const driverArgs=['pointer','pointer','pointer','pointer','pointer','bool','bool','bool','bool','bool'];
 const original=nf(0x12c0514,'void',driverArgs);
 let publishing=false,codec=null;
 function alloc(n){const p=M.alloc(n);p.writeByteArray(new Uint8Array(n));keep.push(p);return p;}
 function readable(p,n){const r=env.Process.findRangeByAddress(p);return !p.isNull()&&r&&r.protection.includes('r')&&p.compare(r.base)>=0&&p.add(n).compare(r.base.add(r.size))<=0;}
 const keys=['saomd_coop_profile_v1',...Array.from({length:3},(_,i)=>['c','m','l'].map(k=>'saomd_coop_'+k+(i+1))).flat()].map(name=>{
  const text=env.Memory.allocUtf8String(name),holder=alloc(8);holder.writePointer(text);keep.push(text);
  const string=alloc(128),object=alloc(128);stringCtor(string,text);objectCtor(object,string,115,0,1);
  return {holder,object,scalar:alloc(8)};
 });
 function localTeam(identity){
  const a=api(),f=formation(a,selectedFormation(context()));if(!readable(f,0x28))throw Error('Selected formation unavailable');
  const first=a.add(0xe0).readPointer(),end=a.add(0xe8).readPointer(),bytes=end.sub(first).toInt32();
  if(bytes<8||bytes>4096*8||bytes%8||!readable(first,bytes))throw Error('Owned character vector invalid');
  const wanted=Array.from({length:3},(_,i)=>f.add(0x10+i*4).readU32());
  const characters=wanted.map(id=>{
   if(id===0)return null;
   for(let i=0;i<bytes;i+=8){const c=first.add(i).readPointer();if(!readable(c,0x98)||c.add(0x10).readU32()!==id)continue;
    if(c.add(0x68).readU64().toString()!==identity.local_native_user_id)throw Error('Formation ownership mismatch');
    return {id,masterId:readMaster(c.add(0x18)),level:readLevel(c.add(0x70))};}
   throw Error('Selected character absent');
  });
  return validateCoopPeerTeam({version:1,uid:identity.native_user_id,characters});
 }
 function publish(table,identity){
  if(publishing)return;publishing=true;
  try{
   const team=localTeam(identity),values=[1,...team.characters.flatMap(c=>c?[c.id,c.masterId,c.level]:[0,0,0])];
   values.forEach((v,i)=>{keys[i].scalar.writeU64(env.uint64(v));write(table,keys[i].holder,keys[i].scalar);});
   report('quest-public-team-published',{characters:team.characters.map(c=>c?{id:c.id,masterId:c.masterId,level:c.level}:null)});
  }finally{publishing=false;}
 }
 function scalar(table,index){
  const object=get(table,keys[index].object);if(object.isNull()||type(object)!==108||dimensions(object)!==0)throw Error('Peer metadata scalar absent');
  const p=data(object);if(!readable(p,8))throw Error('Peer metadata scalar unreadable');
  const n=Number(p.readU64().toString());if(!Number.isSafeInteger(n)||n<0||n>0xffffffff)throw Error('Peer metadata scalar invalid');return n;
 }
 function peer(uid){
  const owner=coop.profileOwnerForPeer(uid);if(!owner)throw Error('Not a current Party peer');
  const begin=owner.add(0x2d0).readPointer(),end=owner.add(0x2d8).readPointer(),bytes=end.sub(begin).toInt32();
  if(bytes<16||bytes>3*16||bytes%16||!readable(begin,bytes))throw Error('Peer roster invalid');
  let actor=0;for(let i=0;i<bytes;i+=16)if(begin.add(i).readU64().toString()===uid)actor=begin.add(i+8).readU32();
  if(!actor)throw Error('Peer actor absent');
  // Original 1596498 reads Client+0xd0. At joined state 15 the room exists;
  // avoid reentering its already-observed getter or its allocating fallback.
  const joined=owner.add(8+0xd0).readPointer();if(!readable(joined,0x90))throw Error('SDK room absent');
  const p=player(joined,actor);if(p.isNull())throw Error('SDK peer absent');
  const table=properties(p);if(scalar(table,0)!==1)throw Error('Peer protocol unsupported');
  const team=validateCoopPeerTeam({version:1,uid,characters:Array.from({length:3},(_,i)=>{
   const id=scalar(table,1+i*3),masterId=scalar(table,2+i*3),level=scalar(table,3+i*3);
   if(!id&&!masterId&&!level)return null;return {id,masterId,level};
  })});
  for(const c of team.characters)if(c&&masterLookup(master(),c.masterId).isNull())throw Error('Peer master absent from original catalog');
  return team;
 }
 function requested(vector){
  if(!readable(vector,16))return null;const first=vector.readPointer(),end=vector.add(8).readPointer(),bytes=end.sub(first).toInt32();
  if(bytes<8||bytes>2*8||bytes%8||!readable(first,bytes))return null;
  const ids=[];for(let i=0;i<bytes;i+=8){const uid=first.add(i).readU64().toString();if(!coop.profileOwnerForPeer(uid))return null;ids.push(uid);}return ids;
 }
 function requestedUri(uri){
  if(!readable(uri,24))return null;const bytes=new Uint8Array(uri.readByteArray(24));
  const length=bytes[0]&1?Number(uri.add(8).readU64().toString()):bytes[0]>>1;
  if(!Number.isInteger(length)||length<1||length>128)return null;
  const start=bytes[0]&1?uri.add(16).readPointer():uri.add(1);if(!readable(start,length))return null;
  const text=start.readUtf8String(length);
  // DummyDriver itself splits the second URI component into comma-separated
  // IDs (12c055c..12c0570). Read no authorization argument or query string.
  if(!/^\/?[A-Za-z_]{1,32}\/[1-9][0-9]{8,9}(?:,[1-9][0-9]{8,9})?(?:\/[A-Za-z_]{1,32})?$/.test(text))return null;
  const ids=text.split('/').filter(Boolean)[1].split(',');return ids.every(id=>coop.profileOwnerForPeer(id))?ids:null;
 }
 const replacement=new env.NativeCallback((...args)=>{
  const ids=requestedUri(args[1]);if(!ids){original(...args);return;}
  const completion=args[4].add(0x20).readPointer();if(completion.isNull())return;
  // Reuse the original callback and parser's native ownership/cache update.
  // No borrowed UserCharacter is cloned or written into a local inventory.
  try{
   const teams=ids.map(peer);if(!codec)codec=env.SAOMDNativeCodec.create(B);
   const closure=alloc(0x60);closure.add(0x40).writePointer(completion);
   // RealDriver 12d9a10..12d9a8c preserves request w6/w5 here. The parser
   // copies +50 to profile+a8 (134a8f0); the original party renderer checks
   // it before reading backup slots (101abc4). Preserve the actual request.
   closure.add(0x50).writeU8(args[6]?1:0);
   closure.add(0x51).writeU8(args[5]?1:0);
   codec.withMap({profile:teams.map(coopOnlineProfile)},map=>parse(closure,env.ptr(0),map));
   report('quest-original-peer-profile-response',{players:teams.length});
  }catch(error){
   report('quest-peer-profile-rejected',{reason:String(error.message).slice(0,100)});
   const failed=new env.NativeFunction(completion.readPointer().add(0x30).readPointer(),'void',Array(4).fill('pointer'));
   // Same failure arguments as original RealDriver callback 1349478..1349494.
   failed(completion,alloc(8),alloc(1),alloc(24));
  }
 },'void',driverArgs);
 const inspected=new Set(),peerProfiles=new Map();let characterReports=0;
 function characterInfo(p){
  if(!readable(p,0x98))return null;
  return {id:p.add(0x10).readU32(),masterId:readMaster(p.add(0x18)),level:readLevel(p.add(0x70))};
 }
 function lookupPeer(value){const uid=value.toUInt32().toString();return coop.profileOwnerForPeer(uid)?uid:null;}
 function inspectProfile(uid,value){
  try{
   if(!coop.profileOwnerForPeer(uid)||!readable(value,0xa8))return;
   const key=value.toString();if(peerProfiles.size<8)peerProfiles.set(key,uid);if(inspected.has(key)||inspected.size>=8)return;inspected.add(key);
   const backups=[];let node=value.add(0x48).readPointer(),end=value.add(0x50);
   for(let i=0;i<3&&!node.equals(end);i++){
    if(!readable(node,0x30))throw Error('Peer backup node unreadable');
    backups.push({slot:node.add(0x20).readU32(),character:characterInfo(node.add(0x28).readPointer())});
    let next=node.add(8).readPointer();
    if(!next.isNull()){for(let depth=0;depth<8;depth++){if(!readable(next,0x18))throw Error('Peer tree bounds');const left=next.readPointer();if(left.isNull())break;next=left;}node=next;}
    else{for(let depth=0;depth<8;depth++){const parent=node.add(0x10).readPointer();if(!readable(parent,8))throw Error('Peer tree parent bounds');if(parent.readPointer().equals(node)){node=parent;break;}node=parent;}}
   }
   report('quest-native-peer-profile-readback',{uid,backupProfilesEnabled:value.add(0xa8).readU8(),leader:characterInfo(value.add(8).readPointer()),backups});
  }catch(error){report('quest-native-peer-profile-readback-rejected',{reason:String(error.message).slice(0,100)});}
 }
 function inspectCharacter(profile,id,value){
  const uid=peerProfiles.get(profile.toString());if(!uid||!coop.profileOwnerForPeer(uid)||characterReports++>=16)return;
  try{report('quest-native-peer-character-lookup',{uid,requestedId:id,character:characterInfo(value)});}catch(_){report('quest-native-peer-character-unreadable');}
 }
 let enabled=false;
 return {publish,peer,requested,lookupPeer,inspectProfile,inspectCharacter,replacement,keep,enable(){
  if(enabled)throw Error('Co-op peer profile adapter already enabled');
  env.Interceptor.replace(B.add(0x12c0514),replacement);enabled=true;
  // Original Town actor creation dereferences the selected formation at
  // e835e8 without a null check. Recover only a missing selection from an
  // existing owned current/user-confirmed formation; never create inventory or save.
  keep.push(env.Interceptor.attach(B.add(0xe835a8),{onEnter(){
   try{
    // Town's first actor is constructed before the scene-ready identity gate.
    // This local ownership repair performs no network operation and must not
    // depend on a readiness flag that requires this very constructor to finish.
    const a=api(),local=a.add(0x80).readU64().toString();if(local!=='1')return;
    const user=a.add(0x60).readPointer();if(!readable(user,0x94))return;
    const wanted=user.add(0x90).readU32();if(!formation(a,wanted).isNull())return;
    const formations=[],characters=[];
    for(const offset of [0xf8,0x110,0xe0]){
     const first=a.add(offset).readPointer(),end=a.add(offset+8).readPointer(),bytes=end.sub(first).toInt32();
     if(bytes<0||bytes>4096*8||bytes%8||bytes&&!readable(first,bytes))throw Error('Town recovery vector bounds');
     for(let i=0;i<bytes;i+=8){const p=first.add(i).readPointer();if(!readable(p,offset===0xe0?0x70:0x28))continue;
      if(offset===0xe0)characters.push({id:p.add(0x10).readU32(),owner:p.add(0x68).readU64().toString()});
      else formations.push({id:p.readU32(),owner:p.add(8).readU64().toString(),leader:p.add(0x10).readU32()});
     }
    }
    const current=selectedFormation(context()),replacementId=chooseTownFormationRecovery(local,current,formations,characters,env.SAOMDTownFormationRecoveryId);
    report('town-missing-formation-selection',{requested:wanted,current,available:formations.map(f=>f.id),recovered:replacementId});
    if(replacementId===null)return;
    const f=formation(a,replacementId);if(!readable(f,0x28)||f.readU32()!==replacementId||f.add(8).readU64().toString()!==local)return;
    user.add(0x90).writeU32(replacementId);
    report('town-owned-formation-selection-recovered',{from:wanted,to:replacementId,backendWritten:false,nativeSaveApiInvoked:false});
   }catch(error){report('town-formation-recovery-rejected',{reason:String(error.message).slice(0,100)});}
  }}));
  report('quest-peer-profile-experiment-enabled',{nativeParser:'0x134973c',battleVerified:false});
 }};
}
if(typeof module!=='undefined')module.exports={validateCoopPeerTeam,coopOnlineProfile,installCoopPeerProfiles,chooseTownFormationRecovery};
