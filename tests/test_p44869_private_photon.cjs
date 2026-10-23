'use strict';
const assert=require('node:assert/strict');
const {installP44869PrivatePhoton,inlinePrivateRoomNumber,summarizeTownRoster,validateTownPeerSnapshot}=require('../client/p44869_private_photon.js');
assert.deepEqual(summarizeTownRoster([{uid:'1',actor:1},{uid:'1',actor:2}]),
  {players:2,distinctActors:2,zeroIds:0,duplicateIds:1});
assert.deepEqual(summarizeTownRoster([{uid:'0',actor:1},{uid:'99',actor:2}]),
  {players:2,distinctActors:2,zeroIds:1,duplicateIds:0});
assert.throws(()=>summarizeTownRoster(Array(65).fill({uid:'1',actor:1})));
assert.throws(()=>summarizeTownRoster([{uid:'secret',actor:1}]));
const CONFIG={appId:'9b037705-051b-4962-bb0a-0b18097520db',developmentAnonymous:true,
 nativeSha256:'76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'};
const STATIC_SHA='482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58';
function fixture(badPrefix=false){
 const nativeImpl=new Map();
 const base=0x10000000,hooks=new Map(),memory=new Map(),rawMemory=new Map(),calls=[],reads=[];let next=0x80000000;
 const prefixes=new Map([[0xc9896c,'f657bda9f44f01a9fd7b02a9'],[0x15959ac,'ff0303d187770090841c0053'],
 [0xc8a300,'f85fbca9f65701a9f44f02a9'],[0xba3f5c,'e0030032c0035fd6f85fbca9'],
 [0x1596b50,'ffc302d1f76302a9977700d0'],[0x1596e84,'00200091865fcf1700200091'],
 [0x1596980,'ffc300d1627700f0f35300a9'],[0x159d9f0,'ff8300d1f37b00a9e10f00f9'],
 [0x15323f0,'fd7bbfa9fd030091a7020b94'],[0xc9d434,'e923bd6df44f01a9fd7b02a9'],
 [0xc8a284,'f44fbea9fd7b01a9fd430091']]);
 for(const [r,p] of [[0xc990f0,'f85fbca9f65701a9f44f02a9'],[0xc8bab8,'f85fbca9f65701a9f44f02a9'],
 [0xc8bca4,'fa67bba9f85f01a9f65702a9'],[0xc99a04,'f85fbca9f65701a9f44f02a9'],
 [0x1598860,'ff4301d1f35300a993770090'],[0xba2194,'f657bda9f44f01a9fd7b02a9'],
 [0xd5c188,'f44fbea9fd7b01a9fd430091'],[0xb2c9d0,'f44fbea9fd7b01a9fd430091'],
 [0xba3d18,'f44fbea9fd7b01a9fd430091'],[0xb0f9f8,'fa67bba9f85f01a9f65702a9'],
 [0xb237b8,'f44fbea9fd7b01a9fd430091'],[0x126caac,'ef3bb66ded33016deb2b026d'],
 [0xdd451c,'08a44ca91f0109eb20010054'],[0xb2d224,'f44fbea9fd7b01a9fd430091'],
 [0x1805340,'f44fbea9fd7b01a9fd430091'],
 [0xd994d4,'fc6fbaa9fa6701a9f85f02a9'],[0xd9594c,'fc6fbaa9fa6701a9f85f02a9'],
 [0xd9c370,'f657bda9f44f01a9fd7b02a9'],[0xd9cb90,'f44fbea9fd7b01a9fd430091'],
 [0xd902f4,'fa67bba9f85f01a9f65702a9'],[0xd90544,'fd7bbfa9fd0300910f2fff97'],
 [0x128093c,'f44fbea9fd7b01a9fd430091'],
 [0x16e4c4c,'001040b9c0035fd6ff0301d1'],[0x15a6268,'00400091c0035fd6ff4300d1'],
 [0x15a6258,'00284039c0035fd601280039'],
 [0xca2568,'f657bda9f44f01a9fd7b02a9'],[0xca3e54,'f85fbca9f65701a9f44f02a9'],
 [0xc8aed4,'f44fbea9fd7b01a9fd430091'],[0xca29c8,'fc6fbda9f44f01a9fd7b02a9'],
 [0xca2c08,'fa67bba9f85f01a9f65702a9'],[0xca3430,'fa67bba9f85f01a9f65702a9'],
 [0xca2ed8,'fc6fbaa9fa6701a9f85f02a9'],[0xca3628,'fa67bba9f85f01a9f65702a9'],
 [0x97c200,'10d800f011ba47f910c23d91'],[0xc8b0ac,'fc6fbaa9fa6701a9f85f02a9'],
 [0xee002c,'e923bd6df44f01a9fd7b02a9'],[0x17adc88,'f44fbea9fd7b01a9fd430091'],
 [0x17b2958,'ccecff17f44fbea9fd7b01a9'],
 [0xc8a340,'f50300aaa04302d14a92f397'],
 [0xe83974,'e923bb6df85f01a9f65702a9'],[0xc8fff8,'fc6fbaa9fa6701a9f85f02a9'],
 [0xde3434,'fc6fbaa9fa6701a9f85f02a9'],
 [0xdde154,'f44fbea9fd7b01a9fd430091'],[0xc7b2b8,'e80300aa000540f9800000b4'],
 [0xe84098,'fa67bba9f85f01a9f65702a9'],[0x12c0b68,'e00318aa00013fd6e0030032'],
 [0x12c0b8c,'e00318aa60bae697'],[0xc8c628,'f85fbca9f65701a9f44f02a9'],
 [0xc8f604,'f44fbea9fd7b01a9fd430091'],[0xc97578,'f657bda9f44f01a9fd7b02a9'],
 [0xc9911c,'688a4c391f05007141030054'],[0xc99128,'74820a912100a052e1d39072'],
 [0xc9918c,'e0430491b856f39768024d39'],[0x15955bc,'00b041b9c0035fd600c00991'],
 [0x159aed8,'ff0301d1f35300a9747700d0']])prefixes.set(r,p);
 class Pointer {
   constructor(value){this.value=value;}
   add(n){return new Pointer(this.value+n);}
   sub(n){return new Pointer(this.value-(typeof n==='number'?n:n.value));}
   equals(other){return this.value===other.value;}
   toString(){return this.value.toString(16);}
   toInt32(){return this.value|0;}
   toUInt32(){return this.value>>>0;}
   replace(p){this.value=p.value;}
   isNull(){return this.value===0;}
   compare(other){return Math.sign(this.value-other.value);}
   readU32(){reads.push(this.value);assert(memory.has(this.value),'unplanned memory read');return memory.get(this.value);}
   readU8(){return this.readU32();}
   readU64(){const value=this.readU32();return {toString:()=>String(value)};}
   writeU64(value){assert.notEqual(typeof value,'string','Native writeU64 requires a UInt64 value');memory.set(this.value,String(value));}
   writeU8(value){memory.set(this.value,value);}
   writeU32(value){memory.set(this.value,value>>>0);}
   readS32(){return this.readU32()|0;}
   readU16(){return this.readU32();}
   readPointer(){return memory.get(this.value)||new Pointer(0);}
   writePointer(value){memory.set(this.value,value);}
   readByteArray(n){return rawMemory.get(this.value)?.subarray(0,n)||Buffer.from(badPrefix?'00'.repeat(n):prefixes.get(this.value-base),'hex');}
   writeByteArray(value){rawMemory.set(this.value,Buffer.from(value));}
 }
 const ptr=n=>new Pointer(n);
 const env={ptr,uint64:value=>({toString:()=>String(value)}),Process:{arch:'arm64',pointerSize:8,getModuleByName:()=>({base:ptr(base),size:0x3000000})},
   Memory:{alloc:n=>{const p=ptr(next);next+=n;return p;},allocUtf8String:s=>{const p=ptr(next++);p.text=s;return p;}},
   NativeFunction:function(address){return (...args)=>{
     calls.push(address.value-base);
     if(nativeImpl.has(address.value-base))return nativeImpl.get(address.value-base)(...args);
     if(address.value-base===0x16eb394)args[0].text=args[1].text;
     if(address.value-base===0x15955bc)return 0;
     return 1;
   };},
   Interceptor:{attach:(address,callbacks)=>{hooks.set(address.value-base,callbacks);return{detach(){hooks.delete(address.value-base);}};}}
 };
 env.Process.findRangeByAddress=p=>p.value>=0x60000000&&p.value<0x60001000?{base:ptr(0x60000000),size:0x1000,protection:'rw-'}:
   p.value>=base&&p.value<base+0x3000000?{base:ptr(base),size:0x3000000,protection:'r--'}:null;
 return {env,hooks,ptr,memory,rawMemory,base,calls,reads,nativeImpl};
}
assert.throws(()=>installP44869PrivatePhoton({...CONFIG,developmentAnonymous:false},fixture().env));
for(const config of [
 {...CONFIG,nativeSha256:STATIC_SHA},
 {...CONFIG,nativeIdentityPatch:{version:1}},
 {...CONFIG,nativeSha256:STATIC_SHA,nativeIdentityPatch:{version:1,patchedSha256:STATIC_SHA,sourceSha256:CONFIG.nativeSha256,codeHex:'00',patches:[]}}
]){const guarded=fixture();assert.throws(()=>installP44869PrivatePhoton(config,guarded.env));assert.equal(guarded.hooks.size,0);}
const staticFixture=fixture(),staticProfile={version:1,sourceSha256:CONFIG.nativeSha256,patchedSha256:STATIC_SHA,
 codeRva:0x21c27f0,dataRva:0x21c28f0,codeHex:'00'.repeat(128),patches:[
 {siteRva:0xc8a358,patchedHex:'26e15414'},{siteRva:0xc8a3b4,patchedHex:'2fe15414'}]};
staticFixture.rawMemory.set(staticFixture.base+staticProfile.codeRva,Buffer.from(staticProfile.codeHex,'hex'));
staticFixture.rawMemory.set(staticFixture.base+staticProfile.dataRva,Buffer.from('SAOMD-TOWN-ID-V1\0'));
for(const p of staticProfile.patches)staticFixture.rawMemory.set(staticFixture.base+p.siteRva,Buffer.from(p.patchedHex,'hex'));
installP44869PrivatePhoton({...CONFIG,nativeSha256:STATIC_SHA,nativeIdentityPatch:staticProfile},staticFixture.env);
assert.equal(staticFixture.hooks.size,10,'A complete static profile passes all pre-hook guards');
const bad=fixture(true);assert.throws(()=>installP44869PrivatePhoton(CONFIG,bad.env));assert.equal(bad.hooks.size,0);
const f=fixture();installP44869PrivatePhoton(CONFIG,f.env);
assert.equal(f.hooks.size,10);
// Co-op production hooks must not invalidate Scout's native opcode guards.
const fs=require('node:fs'),path=require('node:path');
const ownerSource=fs.readFileSync(path.join(__dirname,'../client/r5_owned_native_append_source.js'),'utf8');
const pinned=ownerSource.slice(ownerSource.indexOf('const PIN='),ownerSource.indexOf('const TAG='));
for(const match of pinned.matchAll(/\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]/g))
 assert.equal(f.hooks.has(Number(match[1])),false,'Production co-op hook collides with Scout pin '+match[1]);
function enter(rva,args,thread=1,ret=0){const ctx={threadId:thread,returnAddress:f.ptr(f.base+ret)};f.hooks.get(rva).onEnter.call(ctx,args);return ctx;}
function leave(rva,ctx,value=f.ptr(1)){const fn=f.hooks.get(rva).onLeave;if(fn)fn.call(ctx,value);}
const owner=f.ptr(0x60000000),client=owner.add(8);
const untouched=[client,f.ptr(0),f.ptr(20),f.ptr(30)];
const other=enter(0x15959ac,untouched,1,0xc8a148);leave(0x15959ac,other);
assert.equal(untouched[2].value,20); // Same native callsite alone is insufficient.
const party=enter(0xc9896c,[owner]);
const args=[client,owner,f.ptr(20),f.ptr(30)];
const ctor=enter(0x15959ac,args,1,0xc8a148);leave(0x15959ac,ctor);leave(0xc9896c,party);
assert.equal(args[2].text,CONFIG.appId);
f.memory.set(owner.value,f.ptr(f.base+0x2278718));
const wrapper=enter(0xc8a300,[owner]);
let replaced=false;const result={replace:p=>{assert.equal(p.value,0);replaced=true;}};
const wrong=enter(0xba3f5c,[],1,0xc8a338);leave(0xba3f5c,wrong,result);assert.equal(replaced,false);
const wrongThread=enter(0xba3f5c,[],2,0xc8a334);leave(0xba3f5c,wrongThread,result);assert.equal(replaced,false);
const correct=enter(0xba3f5c,[],1,0xc8a334);leave(0xba3f5c,correct,result);assert.equal(replaced,true);
leave(0xc8a300,wrapper);replaced=false;
const outside=enter(0xba3f5c,[],1,0xc8a334);leave(0xba3f5c,outside,result);assert.equal(replaced,false);
const authArgs=[client,f.ptr(123),f.ptr(124),f.ptr(125),f.ptr(1)];
enter(0x1596b50,authArgs);
assert.notEqual(authArgs[1].value,123);assert.equal(authArgs[3].text,'ns.photonengine.io:5058');assert.equal(authArgs[4].value,0);
const unrelated=[f.ptr(999),f.ptr(123),f.ptr(124),f.ptr(125),f.ptr(1)];enter(0x1596b50,unrelated);
assert.equal(unrelated[1].value,123);assert.equal(unrelated[3].value,125);
let render=enter(0x15323f0,[]);leave(0x15323f0,render);
assert.equal(f.calls.filter(x=>x===0xc9d434).length,0);
enter(0x159d9f0,[client],1,0x159f1b4);
render=enter(0x15323f0,[]);leave(0x15323f0,render);
assert.equal(f.calls.filter(x=>x===0xc8a300).length,0);
assert.equal(f.calls.filter(x=>x===0xc8a284).length,1);
assert.equal(f.calls.filter(x=>x===0xc9d434).length,0);
render=enter(0x15323f0,[]);enter(0xc9d434,[owner]);leave(0x15323f0,render);
assert.equal(f.calls.filter(x=>x===0xc8a300).length,0);
assert.equal(f.calls.filter(x=>x===0xc9d434).length,0); // Never invoke complex game updates through NativeFunction.
enter(0x1596980,[client]);
const retired=[client,f.ptr(123),f.ptr(124),f.ptr(125),f.ptr(1)];enter(0x1596b50,retired);
assert.equal(retired[1].value,123);assert.equal(retired[3].value,125);
console.log('PASS: adapter guards, Party-only constructor, thread/callsite-scoped gate, private endpoint, historical auth removal, unrelated client isolation');
const d=fixture(),events=[];
installP44869PrivatePhoton({...CONFIG,nativeFrameBridge:true,roomDiagnostics:true,
 installNativeTick:()=>({configureRegion:()=>1,track:()=>1,request:()=>1,retire(){},observe(){},dispose(){}}),onEvent:e=>events.push(e)},d.env);
function invoke(r,args,ret=0,thread=1){const c={threadId:thread,returnAddress:d.ptr(d.base+ret)};d.hooks.get(r).onEnter.call(c,args);return c;}
function finish(r,c){d.hooks.get(r).onLeave?.call(c,d.ptr(1));}
const o=d.ptr(0x60000000),p=o.add(8);
const pc=invoke(0xc9896c,[o]);const sc=invoke(0x15959ac,[p,o,d.ptr(20),d.ptr(30)],0xc8a148);
finish(0x15959ac,sc);finish(0xc9896c,pc);
d.memory.set(o.value,d.ptr(d.base+0x2278718));
d.memory.set(o.value+0x334,0);d.memory.set(o.value+0x338,0);
const room=d.ptr(0x60000100),players=d.ptr(0x60000200),options=d.ptr(0x60000300);
d.memory.set(room.value+16,3);d.memory.set(players.value+16,1);
d.memory.set(options.value+10,3);d.memory.set(options.value+32,4);
const op=invoke(0x1598860,[p,d.ptr(0),options]);finish(0x1598860,op);
assert.equal(events.find(e=>e.event==='sdk-room-options').customProperties.entryCount,4);
const cb=invoke(0xc8bca4,[o,d.ptr(1),room,players,d.ptr(0)]);
const info=events.find(e=>e.event==='createReturn-enter');
assert.equal(info.localActor,1);assert.equal(info.errorCode,0);
assert.equal(info.roomProperties.entryCount,3);assert.equal(info.playerProperties.entryCount,1);
const phase=invoke(0xba2194,[]);finish(0xba2194,phase);finish(0xc8bca4,cb);
const n=events.length;const outsideCallback=invoke(0xba2194,[]);finish(0xba2194,outsideCallback);assert.equal(events.length,n);
const invalid=invoke(0xc8bca4,[o,d.ptr(1),d.ptr(0),d.ptr(0xdeadbeef),d.ptr(-2)]);finish(0xc8bca4,invalid);
assert.deepEqual(d.reads,[options.value+10,options.value+32,room.value+16,players.value+16,
 o.value+0x334,o.value+0x338,o.value+0x334,o.value+0x338]);
console.log('PASS: separate callback error/actor fields, bounded table counts, unreadable pointer rejection, callback-scoped markers, no property values read');
// A valid public catalog row, plus a malformed vector, must remain bounded.
const table=d.ptr(0x60000400),vt=table.sub(32),vec=table.add(24),row=table.add(60),rowvt=d.ptr(0x60000480);
for(const [address,value] of [[table.value,32],[vt.value,8],[vt.value+6,8],[table.value+8,16],
 [vec.value,1],[vec.value+4,32],[row.value,-68],[rowvt.value,18],[rowvt.value+6,4],
 [rowvt.value+8,8],[rowvt.value+16,16],[row.value+4,15],[row.value+8,50005],[row.value+16,1]])d.memory.set(address,value);
const cb2=invoke(0xc8bca4,[o,d.ptr(1),room,players,d.ptr(0)]);
const lookup=invoke(0xba3d18,[],0xc8bd94);d.hooks.get(0xba3d18).onLeave.call(lookup,table);
assert.deepEqual(events.find(e=>e.event==='native-entry-item-requirements').requirements,[{type:15,itemId:50005,requiredAmount:1}]);
d.memory.set(vec.value,65);
const malformed=invoke(0xba3d18,[],0xc8bd94);d.hooks.get(0xba3d18).onLeave.call(malformed,table);
assert.equal(events.filter(e=>e.event==='native-entry-item-requirements').at(-1).requirements,null);
finish(0xc8bca4,cb2);
console.log('PASS: bounded public requirement decoding and oversized vector rejection');
// Listener metadata must only be read inside the accepted-room state dispatch.
const thunk=d.ptr(0x60000500),listener=d.ptr(0x60000600),callable=d.ptr(0x60000700),stateEvent=d.ptr(0x60000900);
const vtable=d.ptr(d.base+0x21e2908),target=d.ptr(d.base+0xd9d850);
d.memory.set(thunk.value+8,listener);d.memory.set(listener.value+160,callable);
d.memory.set(callable.value,vtable);d.memory.set(vtable.value+48,target);
for(const [i,b] of [0,4,5].entries())d.memory.set(stateEvent.value+i,b);
const before=events.length;const external=invoke(0x1805340,[thunk]);finish(0x1805340,external);
assert.equal(events.length,before);
const cb3=invoke(0xc8bca4,[o,d.ptr(1),room,players,d.ptr(0)]);
const notAccepted=events.length;const unrelatedThunk=invoke(0x1805340,[thunk]);finish(0x1805340,unrelatedThunk);
assert.equal(events.length,notAccepted);
const accepted=invoke(0xb0f9f8,[stateEvent]);
const scoped=invoke(0x1805340,[thunk]);finish(0x1805340,scoped);
assert.equal(events.filter(e=>e.event==='accepted-room-listener-enter').at(-1).invokeRva,target.sub(d.ptr(d.base)).toString());
finish(0xb0f9f8,accepted);
const ended=events.length;const afterAccepted=invoke(0x1805340,[thunk]);finish(0x1805340,afterAccepted);
assert.equal(events.length,ended);finish(0xc8bca4,cb3);
console.log('PASS: Cocos listener trace gated to accepted-room dispatch only');

// Town is a distinct original owner, with a distinct Photon application version.
// Its own scheduler services it: enabling Town never requests the Party tick.
const t=fixture(),townEvents=[];let partyRequests=0;
let fatalHandler;
t.env.Process.setExceptionHandler=fn=>{fatalHandler=fn;};
installP44869PrivatePhoton({...CONFIG,townNetwork:true,nativeFrameBridge:true,
 installNativeTick:()=>({configureRegion:()=>1,track:()=>1,request(){partyRequests++;return 1;},retire(){},observe(){},dispose(){}}),
 onEvent:e=>townEvents.push(e)},t.env);
assert.equal(fatalHandler({type:'access-violation',context:{pc:t.ptr(t.base+0x1234),lr:t.ptr(0)},memory:{operation:'read'}}),false);
assert.equal(townEvents.at(-1).pcRva,'1234');
assert.equal(townEvents.at(-1).lrRva,'outside-game');
assert.equal(fatalHandler({}),false);
const fp=t.ptr(0x60000800);
t.memory.set(fp.value,fp.add(16));t.memory.set(fp.value+8,t.ptr(t.base+0x5678));
t.memory.set(fp.value+16,fp.add(16));t.memory.set(fp.value+24,t.ptr(t.base+0x7890));
assert.equal(fatalHandler({type:'access-violation',context:{pc:t.ptr(t.base+0x1234),lr:t.ptr(0),fp}}),false);
assert.deepEqual(townEvents.at(-1).frames,['5678','7890']);
function townEnter(r,args,ret=0,thread=1){const c={threadId:thread,returnAddress:t.ptr(t.base+ret)};t.hooks.get(r).onEnter.call(c,args);return c;}
function townLeave(r,c,v=t.ptr(1)){t.hooks.get(r).onLeave?.call(c,v);}
const town=t.ptr(0x60000000),tc=town.add(8);
const construction=townEnter(0xca2568,[town]);
const sdkArgs=[tc,town,t.ptr(20),t.ptr(30)];
const sdk=townEnter(0x15959ac,sdkArgs,0xc8a148);townLeave(0x15959ac,sdk);townLeave(0xca2568,construction);
assert.equal(sdkArgs[2].text,CONFIG.appId);
assert.equal(sdkArgs[3].text,'saomd-p44869-private-town-dev-v1');
assert(townEvents.some(e=>e.event==='town-client-configured'));
for(const [off,value] of [[0x298,1],[0x321,0],[0x322,1]])t.memory.set(town.value+off,value);
t.memory.set(town.value,t.ptr(t.base+0x2278c58));
const tw=townEnter(0xc8a300,[town]);let townGate=false;
const gate=townEnter(0xba3f5c,[],0xc8a334);townLeave(0xba3f5c,gate,{replace(){townGate=true;}});
assert.equal(townGate,true);townLeave(0xc8a300,tw);
townEnter(0x159d9f0,[tc],0x159f1b4);assert.equal(partyRequests,0);
for(let i=0;i<2;i++){const u=townEnter(0xc8aed4,[town]);townLeave(0xc8aed4,u);}
assert.equal(townEvents.filter(e=>e.event==='townUpdate-enter').length,1);
assert.equal(t.calls.includes(0xc8aed4),false);assert.equal(t.calls.includes(0xc9d434),false);
// Authenticated wire identity is scoped to the exact Town uid serialization;
// the native account and ownership ID are preserved. Self is aliased locally
// by actor number; other actors keep their distinct server ID.
let identityPolls=0;
t.env.SAOMDMultiplayerIdentityProbe={poll(){identityPolls++;},
 mapping:()=>({native_user_id:'100000000',local_native_user_id:'1'})};
const identityFrame=townEnter(0xc8a300,[town]);
const api=t.ptr(0x60000900);t.memory.set(api.value+0x80,'1');t.rawMemory.set(api.value+0x80,Buffer.alloc(0x28));
const identityRead={context:{x19:town,x0:api},threadId:1};
t.hooks.get(0xc8a340).onEnter.call(identityRead);
assert.equal(identityRead.context.x0.add(0x80).readU64().toString(),'100000000');
assert.equal(api.add(0x80).readU64().toString(),'1');
const unrelatedRead={context:{x19:town,x0:api},threadId:1};
t.memory.set(town.value,t.ptr(t.base+0x2278718));
t.hooks.get(0xc8a340).onEnter.call(unrelatedRead);
assert.equal(unrelatedRead.context.x0,api);t.memory.set(town.value,t.ptr(t.base+0x2278c58));
assert.equal(t.hooks.has(0xdce210),false,'Do not intercept the shared GameApi singleton getter');
assert.equal(t.hooks.get(0xc8a340).onLeave,undefined,'Projection must not depend on a return hook');
townLeave(0xc8a300,identityFrame);
const entries=t.ptr(0x60000a00);t.memory.set(town.value+0x318,2);
t.memory.set(town.value+0x2d0,entries);t.memory.set(town.value+0x2d8,entries.add(32));
t.memory.set(entries.value,'100000001');t.memory.set(entries.value+8,1);
t.memory.set(entries.value+16,'100000000');t.memory.set(entries.value+24,2);
const roster=townEnter(0xc8b0ac,[town]);townLeave(0xc8b0ac,roster);
assert.equal(entries.readU64().toString(),'100000001');
assert.equal(entries.add(16).readU64().toString(),'1');
assert.deepEqual(townEvents.at(-1).players,2);assert.equal(townEvents.at(-1).duplicateIds,0);
const nextUpdate=townEnter(0xc8aed4,[town]);townLeave(0xc8aed4,nextUpdate);assert.equal(identityPolls,1);
// Only the original connected TownLogic snapshot gets the wire identity.
t.memory.set(town.value+0x298,5);
for(let i=0;i<8;i++){
 const args=[t.ptr(0),t.ptr(1),t.ptr(0),t.ptr(2)];townEnter(0xc8fff8,args,0xe83a58);
 assert.equal(args[1].value,100000000);
}
for(const [source,caller,state] of [[1,0xe83a54,5],[99,0xe83a58,5],[1,0xe83a58,4]]){
 t.memory.set(town.value+0x298,state);const args=[t.ptr(0),t.ptr(source),t.ptr(0),t.ptr(2)];
 townEnter(0xc8fff8,args,caller);assert.equal(args[1].value,source);
}
assert.equal(api.add(0x80).readU64().toString(),'1');
console.log('PASS: Town snapshots consistently translate only the connected local source at the pinned original caller');
t.env.SAOMDMultiplayerIdentityProbe.mapping=()=>{throw Error('not ready');};
const waitingFrame=townEnter(0xc8a300,[town]);let opened=false;
const waitingGate=townEnter(0xba3f5c,[],0xc8a334);townLeave(0xba3f5c,waitingGate,{replace(){opened=true;}});
assert.equal(opened,false);townLeave(0xc8a300,waitingFrame);
delete t.env.SAOMDMultiplayerIdentityProbe;
// A live Town may reject only the observed destructor-as-getter dispatch.
const field=t.ptr(0x60000400),controller=t.ptr(0x60000800),controllerVtable=t.ptr(t.base+0x221dd78);
t.memory.set(field.value,t.ptr(t.base+0x22cae90));
t.memory.set(field.value+0x360,controller);t.memory.set(controller.value,controllerVtable);
t.memory.set(town.value+0x298,5);
t.memory.set(controllerVtable.value+0x520,t.ptr(t.base+0xf5a530));
townEnter(0xee002c,[field]);assert.equal(t.memory.get(field.value+0x360),controller);
t.memory.set(controllerVtable.value+0x520,t.ptr(t.base+0x17adc88));
townEnter(0xee002c,[field]);assert.equal(t.memory.get(field.value+0x360).value,0);
assert.equal(townEvents.at(-1).event,'town-invalid-field-controller-cleared');
t.memory.set(field.value+0x360,controller);
t.memory.set(controllerVtable.value+0x520,t.ptr(t.base+0x17b2958));
townEnter(0xee002c,[field]);assert.equal(t.memory.get(field.value+0x360).value,0);
assert.equal(townEvents.at(-1).event,'town-invalid-field-controller-cleared');
// The thunk alone must not reject an unknown controller type.
t.memory.set(field.value+0x360,controller);t.memory.set(controller.value,t.ptr(t.base+0x221d858));
t.memory.set(t.base+0x221d858+0x520,t.ptr(t.base+0x17b2958));
townEnter(0xee002c,[field]);assert.equal(t.memory.get(field.value+0x360),controller);
t.memory.set(controller.value,controllerVtable);
t.memory.set(field.value+0x360,controller);t.memory.set(town.value+0x298,1);
townEnter(0xee002c,[field]);assert.equal(t.memory.get(field.value+0x360),controller);
t.memory.set(town.value+0x298,5);t.memory.set(field.value,t.ptr(t.base+0x22ca790));
townEnter(0xee002c,[field]);assert.equal(t.memory.get(field.value+0x360),controller);
assert.equal(t.hooks.has(0x97c200),false,'Do not attach Frida to an unsupported PLT entry');
// Reused / incorrect owner types must never open the scoped offline gate.
t.memory.set(town.value,t.ptr(t.base+0x2278718));
const stale=townEnter(0xc8a300,[town]);townGate=false;
const refused=townEnter(0xba3f5c,[],0xc8a334);townLeave(0xba3f5c,refused,{replace(){townGate=true;}});
assert.equal(townGate,false);townLeave(0xc8a300,stale);
for(const match of pinned.matchAll(/\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]/g))
 assert.equal(t.hooks.has(Number(match[1])),false,'Town hook collides with Scout pin');
console.log('PASS: Town constructor isolation, separate room namespace, original scheduling, stale owner rejection and Scout pin preservation');

// Only a native create operation with an empty inline name gets the fallback.
const h=fixture();installP44869PrivatePhoton({...CONFIG,nativeFrameBridge:true,repairEmptyPartyName:true,
 installNativeTick:()=>({configureRegion:()=>1,track:()=>1,request:()=>1,retire(){},observe(){},dispose(){}})},h.env);
function hostEnter(r,args,ret=0){const c={threadId:1,returnAddress:h.ptr(h.base+ret)};h.hooks.get(r).onEnter.call(c,args);return c;}
const host=h.ptr(0x60000000),hostCtor=hostEnter(0xc9896c,[host]);
const hostSdk=hostEnter(0x15959ac,[host.add(8),host,h.ptr(20),h.ptr(30)],0xc8a148);
h.hooks.get(0x15959ac).onLeave.call(hostSdk);h.hooks.get(0xc9896c).onLeave.call(hostCtor);
h.memory.set(host.value,h.ptr(h.base+0x2278718));
for(const [state,mode,name,quest,expected] of [[3,0,0,4202021,1],[3,0,10,4202021,0],
 [3,1,0,4202021,1],[1,0,0,4202021,0],[3,0,0,0,0]]){
 for(const [off,value] of [[0x298,state],[0x322,mode],[0x2a0,name],[0x334,quest]])h.memory.set(host.value+off,value);
 hostEnter(0xc990f0,[host]);assert.equal(h.memory.get(host.value+0x322),expected);
}
console.log('PASS: original numbered-room generation selected only for empty-name native creation; named rooms and invalid contexts preserved');
function numberBytes(value){const b=Buffer.alloc(24);b[0]=value.length*2;b.write(value,1);return b;}
for(const value of ['1234','123456','ab123','12 34'])assert.equal(inlinePrivateRoomNumber(numberBytes(value)),null);
const longString=numberBytes('12345');longString[0]|=1;assert.equal(inlinePrivateRoomNumber(longString),null);
const unterminated=numberBytes('12345');unterminated[6]=1;assert.equal(inlinePrivateRoomNumber(unterminated),null);
h.memory.set(host.value+0x322,1);
h.rawMemory.set(host.value+0x2a0,numberBytes('12345'));h.rawMemory.set(host.value+0x340,Buffer.alloc(24));
const publish=()=>h.hooks.get(0xc9918c).onEnter.call({context:{x19:host}});
publish();assert.equal(inlinePrivateRoomNumber(h.rawMemory.get(host.value+0x340)),'12345');
h.rawMemory.set(host.value+0x2a0,numberBytes('23456'));publish();
assert.equal(inlinePrivateRoomNumber(h.rawMemory.get(host.value+0x340)),'23456');
h.rawMemory.set(host.value+0x340,numberBytes('99999'));publish();
assert.equal(inlinePrivateRoomNumber(h.rawMemory.get(host.value+0x340)),'99999');
for(const match of pinned.matchAll(/\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]/g))
 assert.equal(h.hooks.has(Number(match[1])),false,'Party-number hook collides with Scout pin');
console.log('PASS: publish real native room name to absent public number before property serialization; bounded strings, retries and initialized values preserved');
{
const publicPeer={version:1,uid:'100000001',characterId:7,masterId:226010,level:70};
assert.deepEqual(validateTownPeerSnapshot(publicPeer),publicPeer);
for(const change of [{uid:'1'},{uid:'2147483648'},{characterId:0},{characterId:4097},{masterId:0},{level:0},{level:1001},{version:2}])
 assert.throws(()=>validateTownPeerSnapshot({...publicPeer,...change}));
const p=fixture(),peerEvents=[];
for(const [at,data] of staticFixture.rawMemory)p.rawMemory.set(at,data);
p.env.SAOMDMultiplayerIdentityProbe={mapping:()=>({native_user_id:'100000000',local_native_user_id:'1'})};
installP44869PrivatePhoton({...CONFIG,nativeSha256:STATIC_SHA,nativeIdentityPatch:staticProfile,
 townNetwork:true,nativeFrameBridge:true,restoreTownPeerProfiles:true,
 installNativeTick:()=>({configureRegion:()=>1,track:()=>1,request:()=>1,retire(){},observe(){},dispose(){}}),
 onEvent:e=>peerEvents.push(e)},p.env);
function peerEnter(r,args=[],ret=0,context={}){const c={threadId:1,returnAddress:p.ptr(p.base+ret),context};p.hooks.get(r).onEnter?.call(c,args);return c;}
function peerLeave(r,c,v=p.ptr(1)){p.hooks.get(r).onLeave?.call(c,v);}
const pt=p.ptr(0x60000000),pc=peerEnter(0xca2568,[pt]);
const pa=[pt.add(8),pt,p.ptr(20),p.ptr(30)],ps=peerEnter(0x15959ac,pa,0xc8a148);
peerLeave(0x15959ac,ps);peerLeave(0xca2568,pc);
assert.equal(pa[3].text,'saomd-p44869-private-town-dev-v4');
p.memory.set(pt.value,p.ptr(p.base+0x2278c58));p.memory.set(pt.value+0x298,5);
const pf=peerEnter(0xc8a300,[pt]);peerLeave(0xc8a300,pf);
const pr=p.ptr(0x60000200);p.memory.set(pt.value+0x2d0,pr);p.memory.set(pt.value+0x2d8,pr.add(32));
p.memory.set(pr.value,'1');p.memory.set(pr.value+16,publicPeer.uid);
const ids=p.ptr(0x60000300),vector=p.ptr(0x60000320);p.memory.set(ids.value,publicPeer.uid);
p.memory.set(vector.value,ids);p.memory.set(vector.value+8,ids.add(8));
peerEnter(0xde3434,[p.ptr(0),vector],0xe83bc4);
assert.equal(p.memory.get(vector.value+8).value,ids.value,'No generated profile before valid peer metadata');
p.nativeImpl.set(0xb31cf4,()=>p.ptr(0x60000900));
let packetUid=publicPeer.uid;
p.nativeImpl.set(0xc9519c,()=>4);p.nativeImpl.set(0xc951a4,()=>({toString:()=>packetUid}));
p.nativeImpl.set(0xc8f604,(_m,key)=>({4:7,192:1,193:226010,194:70}[key]||0));
peerEnter(0xe84098,[p.ptr(0),p.ptr(0x60000380)]);
assert(peerEvents.some(e=>e.event==='town-public-peer-character-received'));
p.memory.set(vector.value+8,ids.add(8));peerEnter(0xde3434,[p.ptr(0),vector],0xe83bc4);
assert.equal(p.memory.get(vector.value+8).value,ids.value+8);
const remote=p.ptr(0x60000400);p.memory.set(remote.value+0x68,publicPeer.uid);p.memory.set(remote.value+0x10,1);
const mc={x24:remote,x1:p.ptr(11001)};peerEnter(0x12c0b68,[],0,mc);
assert.equal(mc.x1.value,publicPeer.masterId);assert.equal(p.memory.get(remote.value+0x10),7);
const lc={x24:remote,x1:p.ptr(1)};peerEnter(0x12c0b8c,[],0,lc);assert.equal(lc.x1.value,70);
// The same construction sites cannot modify the local owner's character.
p.memory.set(remote.value+0x68,'1');const untouched={x24:remote,x1:p.ptr(11001)};
peerEnter(0x12c0b68,[],0,untouched);assert.equal(untouched.x1.value,11001);
p.memory.set(remote.value+0x68,publicPeer.uid);
const profile=p.ptr(0x60000600),user=p.ptr(0x60000700);
p.memory.set(profile.value,user);p.memory.set(profile.value+8,remote);p.memory.set(profile.value+0x58,1);p.memory.set(user.value,publicPeer.uid);
p.nativeImpl.set(0xb2c9d0,()=>226010);
const lookup=peerEnter(0xdde154,[p.ptr(0),p.ptr(100000001)]);peerLeave(0xdde154,lookup,profile);
assert.notEqual(profile.value,0);
p.nativeImpl.set(0xb2c9d0,()=>11001);const wrong=p.ptr(profile.value);
peerLeave(0xdde154,peerEnter(0xdde154,[p.ptr(0),p.ptr(100000001)]),wrong);assert.equal(wrong.value,0,'Wrong generated master never reaches avatar lookup');
let publishedUid=null;packetUid='1';p.nativeImpl.set(0xc98680,(_d,_k,value)=>{publishedUid=value.readU64().toString();});
peerEnter(0xc8c628,[pt,p.ptr(1),p.ptr(0x60000800)]);assert.equal(publishedUid,'100000000');
publishedUid=null;p.memory.set(pt.value,p.ptr(p.base+0x2278718));peerEnter(0xc8c628,[pt,p.ptr(1),p.ptr(0x60000800)]);assert.equal(publishedUid,null);
let battleDispatch=null;
p.env.SAOMDCoopBattleLifecycle={translateBattleSender(owner,packet){battleDispatch={owner,packet};}};
const battlePacket=p.ptr(0x60000800);peerEnter(0xc8c628,[pt,p.ptr(1),battlePacket]);
assert.equal(battleDispatch.owner.value,pt.value);assert.equal(battleDispatch.packet.value,battlePacket.value);
assert.equal(publishedUid,null,'delegation does not apply the Town identity path to Party');
assert.equal(p.hooks.has(0xc6f510),false,'Preserve original ownership/Scout setter pins');
console.log('PASS: public Town metadata is bounded, room-peer scoped and required before original remote profile construction; local ownership and Party traffic preserved');

}

{
 const r=fixture(),events=[];installP44869PrivatePhoton({...CONFIG,onEvent:e=>events.push(e.event)},r.env);
 const own=r.ptr(0x60000000),cli=own.add(8);
 const call=(at,args,ret=0)=>{const c={threadId:1,returnAddress:r.ptr(r.base+ret)};r.hooks.get(at).onEnter.call(c,args);return c;};
 const leave=(at,c)=>r.hooks.get(at).onLeave?.call(c,r.ptr(1));
 const pc=call(0xc9896c,[own]),sc=call(0x15959ac,[cli,own,r.ptr(20),r.ptr(30)],0xc8a148);leave(0x15959ac,sc);leave(0xc9896c,pc);r.memory.set(own.value,r.ptr(r.base+0x2278718));
 call(0x159d9f0,[cli],0x159f1b4);
 r.memory.set(own.value+0x1b8,15);r.memory.set(own.value+0x298,5);r.memory.set(own.value+0x483,3);call(0x159d9f0,[cli],0x159f1b4);assert.equal(events.includes('ended-party-request-rearmed'),false);
 r.memory.set(own.value+0x1b8,1);r.memory.set(own.value+0x298,9);r.memory.set(own.value+0x483,0);call(0x159d9f0,[cli],0x159f1b4);assert.equal(events.includes('ended-party-request-rearmed'),true,JSON.stringify(events));
}
