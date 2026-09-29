'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),vm=require('node:vm');
const STARTER=11001,SIZE=40330480,BASE=0x50000000;
const ADDON=fs.readFileSync('client/r5_k2_native_starter_level_source.js','utf8');
const GATE=fs.readFileSync('client/r5_k2_verified_starter_gate.mjs','utf8').replace('export function resolveK2SingleStarter(','function resolveK2SingleStarter(');
const PIN=new Map([[0x012be1ec,0x97e6c5d1],[0x012be1f0,0x2a0003e1],[0x012be1f4,0xaa1903e0],[0x012be1f8,0x97e6c4c6],[0x012be1fc,0xaa1903e0],[0x00c6f510,0xa9be4ff4],[0x00c6f520,0x9101c260],[0x00c6f524,0x97fb23ad],[0x00c6f52c,0x97fffec6],[0x00c6f53c,0x17ffff21],[0x00b383d8,0xa9ba6ffc],[0x00b2d224,0xa9be4ff4],[0x00dda7f0,0x91038000],[0x00dda7f4,0xd65f03c0]]);
function bl(at,target){const diff=(target-at)/4;assert.equal(diff|0,diff);return (0x94000000|(diff&0x03ffffff))>>>0;}
PIN.set(0x011ac684,bl(0x011ac684,0x00dda7f0));
function frame(overrides={}){return {epoch:3,snapshot:{scope:'r5-validated-in-process-owned-snapshot',build:555,originalV05aVerifierPassed:true,count:1,formationRevision:2,entries:[{masterId:11001,rarity:1,authoritativeLevel:1,backendOwnedId:5,copies:1}],party:[{slot:1,masterId:11001}],...overrides}};}
function mock(overrides={}){
 const words=new Map(PIN);for(const [key,val] of Object.entries(overrides))words.set(Number(key),val);
 const state={nativeLevel:70,masterId:11001,localId:1,recomputations:0};
 const char=BASE+0x3100000,header=BASE+0x3150000,vector=BASE+0x3150100;
 const memory=new Map([[header,vector],[header+8,vector+8],[vector,char]]),hooks=new Map(),logs=[];
 const B={armed:false,disposed:false,frame:null,install(_invalid,logger){this.armed=true;logger('original-v05a-readonly-verifier-bridge-armed',{});},current(){return this.frame;},dispose(){this.armed=false;this.disposed=true;}};
 class P{constructor(n){this.n=n;}add(n){return new P(this.n+n);}sub(p){return new P(this.n-p.n);}equals(p){return p instanceof P&&this.n===p.n;}isNull(){return this.n===0;}toInt32(){return this.n|0;}toUInt32(){return this.n>>>0;}readU32(){return words.get(this.n-BASE)??0;}readS32(){return this.n===char+0x10?state.localId:0;}readPointer(){return new P(memory.get(this.n)??0);}}
 const ptr=n=>new P(n instanceof P?n.n:n);
 const prior=[],env={Memory:{allocUtf8String:s=>s},Module:{getGlobalExportByName:()=>ptr(BASE+0x3900000)},Process:{arch:'arm64',pointerSize:8,attachModuleObserver({onAdded}){onAdded({name:'libcocos2dcpp.so',base:ptr(BASE),size:SIZE});return {detach(){}};}},Interceptor:{attach(p,h){hooks.set(p.n,h);return {detach(){hooks.delete(p.n);}};}},NativeFunction:function(address){switch(address.n-BASE){case 0x00b2c9d0:return ()=>state.masterId;case 0x00b2d224:return ()=>state.nativeLevel;case 0x00c6f510:return (_c,lv)=>{state.nativeLevel=lv;state.recomputations++;};default:return (_level,_tag,msg)=>{logs.push(JSON.parse(msg.slice(msg.indexOf('{'))));return 0;};}},ptr,console,SAOMDR5OriginalVerifierBridge:B,rpc:{exports:{init(stage){prior.push(stage);},status(){return {k1StillAttached:true};},dispose(){prior.push('disposed');}}}};
 env.globalThis=env;vm.createContext(env);
 const prelude='function validateR5Snapshot(){throw Error("mock: original bridge already supplies only validated snapshots");} const STARTER=11001,SIZE=40330480;let base=ptr(0x50000000),disposed=false,current={starter:1},lastComplete={exactOriginalSourceShape:true,starter:1};function targetOfBl(word,at){if(((word&0xfc000000)>>>0)!==0x94000000)return null;let imm=word&0x03ffffff;if(imm&0x02000000)imm-=0x04000000;return at+imm*4;}';
 vm.runInContext(prelude+GATE+'\n'+ADDON,env,{filename:'K2-native-source.js'});
 function callSetter(level=70,from=0x012be1fc){const h=hooks.get(BASE+0x00c6f510);assert.ok(h);const args=[ptr(char),ptr(level)],ctx={returnAddress:ptr(BASE+from)};h.onEnter.call(ctx,args);state.nativeLevel=args[1].toInt32();h.onLeave.call(ctx);return args[1].toInt32();}
 function memberSelection(){const h=hooks.get(BASE+0x00dda7f0);assert.ok(h);const ctx={returnAddress:ptr(BASE+0x011ac688)};h.onEnter.call(ctx);h.onLeave.call(ctx,ptr(header));}
 return {B,state,logs,hooks,prior,api:env.rpc.exports,callSetter,memberSelection};
}
test('verified real singleton Kirito profile changes original constructor writer 70 to 1 and readback succeeds',()=>{const m=mock();m.B.frame=frame();m.api.init('early');assert.equal(m.api.status().k2.nativeHookReady,true);const actual=m.callSetter();assert.equal(actual,1,JSON.stringify({state:m.api.status().k2,logs:m.logs}));assert.equal(m.api.status().k2.verifiedWrites,1);assert.equal(m.api.status().k2.lastRoute,'original-constructor');assert.equal(m.logs.some(x=>x.event==='original-constructor-native-level-readback-pass'),true);m.api.dispose();assert.equal(m.api.status().k2.nativeHookReady,false);assert.deepEqual(m.prior,['early','disposed']);});
test('verified profile not yet ready: keep native 70, then use original protected writer at real Member Selection',()=>{const m=mock();m.api.init('early');assert.equal(m.callSetter(),70);assert.equal(m.state.recomputations,0);assert.equal(m.api.status().k2.deferredCount,1);m.B.frame=frame();m.memberSelection();assert.equal(m.state.nativeLevel,1,JSON.stringify({state:m.api.status().k2,logs:m.logs}));assert.equal(m.state.recomputations,1);assert.equal(m.api.status().k2.lastRoute,'original-game-member-selection');m.memberSelection();assert.equal(m.state.recomputations,1);});
test('no verified profile, two owned, newer Level2 or wrong Party cannot overwrite working K1',()=>{for(const invalid of [frame({originalV05aVerifierPassed:false}),frame({count:2}),frame({entries:[{masterId:11001,rarity:1,authoritativeLevel:2,backendOwnedId:5,copies:1}]}),frame({party:[{slot:1,masterId:11002}]}),null]){const m=mock();m.B.frame=invalid;m.api.init('early');assert.equal(m.callSetter(),70);m.memberSelection();assert.equal(m.state.nativeLevel,70);assert.equal(m.state.recomputations,0);}});
test('other original callers do not receive an unconditional global protected Level write',()=>{const m=mock();m.B.frame=frame();m.api.init('early');assert.equal(m.callSetter(70,0x1111111),70);assert.equal(m.api.status().k2.verifiedWrites,0);});
test('real K1 first Interceptor.patch on getter 0xDDA7F0 must not block later K2 protected setter hook',()=>{
 const m=mock({
   [0x00dda7f0]:0x14000010,
   [0x00dda7f4]:0xd503201f
 });
 m.B.frame=frame();
 m.api.init('early');
 assert.equal(m.api.status().k2.nativeHookReady,true);
 assert.equal(m.callSetter(),1);
 assert.equal(m.api.status().k2.verifiedWrites,1);
});
test('tampering with original protection instructions rejects K2 without disabling unchanged K1',()=>{const m=mock({[0x00c6f524]:0x12345678});m.B.frame=frame();m.api.init('early');assert.equal(m.api.status().k2.nativeHookReady,false);assert.equal(m.hooks.size,0);assert.equal(m.api.status().k1.k1StillAttached,true);assert.equal(m.logs.some(x=>x.event==='k2-native-hook-unavailable-pinned-original-opcode'),true);});
