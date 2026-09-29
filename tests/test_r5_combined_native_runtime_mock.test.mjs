import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import {assembleR5NativeSource} from '../tools/build_r5_integrated_source.mjs';

const UUID='5f81231a-1111-4444-8888-822248423537';
const CODE='SAO-0A3A7E7FB70EE041F5A9';
const PROFILE_URL='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/v1/owned-profile';
const profile=(extra=false)=>({
 version:1,build:555,scope:'registered-owned-profile',complete:true,
 player:{id:UUID,player_code:CODE,display_name:'Adventurer',rank:1,rank_exp:0,diamonds:0},
 formation_revision:1,
 inventory:[{character_id:11001,backend_owned_id:68996,name:'Kirito',rarity:1,
   level:1,copies:1,sprite_image:'1_kirito_11001'},
  ...(extra?[{character_id:12001,backend_owned_id:68997,name:'Asuna',rarity:4,
    level:7,copies:1,sprite_image:'asu_12001'}]:[])],
 party:[{slot:1,character_id:11001,backend_owned_id:68996}],
 favorite_character_id:11001
});
class Ptr{
 constructor(addr,d){this.addr=addr;this.d=d;}
 add(n){return new Ptr(this.addr+n,this.d);}
 sub(other){return new Ptr(this.addr-other.addr,this.d);}
 compare(other){return Math.sign(this.addr-other.addr);}
 toUInt32(){return this.addr>>>0;}
 isNull(){return this.addr===0;}
 equals(other){return this.addr===other.addr;}
 toString(){return '0x'+this.addr.toString(16);}
 readPointer(){return this.d.mem.get(this.addr)||new Ptr(0,this.d);}
 writePointer(p){
  if(this.addr<0x70000000)throw Error('attempt to rewrite original native memory');
  this.d.mem.set(this.addr,p);
 }
 readU32(){return this.d.words.get(this.addr)??0;}
 readS32(){return this.d.chars.get(this.addr-0x10)?.local??-1;}
}
const signatures=[
 [0xdda7f0,0x91038000],[0xdda7f4,0xd65f03c0],
 [0x11abc4c,0xa9ba6ffc],[0x11abc8c,0xaa0103f4],
 [0x11abcd4,0xa9402688],[0x11abd00,0xf8797908],
 [0x11abd04,0xb9401116],[0x11abec4,0xd63f0100],
 [0x11abf00,0xd65f03c0],[0x11ac6cc,0xf9400268],
 [0x11ac6d0,0xf943b108],[0x11ac6d4,0x910003e1],
 [0x11ac6d8,0xaa1303e0],[0x11ac6dc,0xd63f0100],
 [0x11aed2c,0x9101c2c0],[0x11aed30,0x97e5f93d],
 [0x11aed34,0x2a0003e1],[0x11aed38,0x2a1f03e2],
 [0x11aed3c,0xaa1303e0],[0x11aed40,0x97f9c7d1],
 [0x11af8d0,0x9101c320],[0x11af8d4,0x97e5f654],
 [0x11af8d8,0x2a0003e1],[0x11af8dc,0x2a1f03e2],
 [0x11af8e0,0xaa1303e0],[0x11af8e4,0x97f9c4e8]
];
function makeHarness({hasBackend=true,extra=false}={}){
 const d={mem:new Map(),chars:new Map(),words:new Map(),handles:[],next:0x70000000,logs:[]};
 const ptr=x=>new Ptr(x,d),base=ptr(0x10000000);
 const kirito=ptr(0x500000),asuna=ptr(0x510000);
 d.chars.set(kirito.addr,{local:71,master:11001});
 d.chars.set(asuna.addr,{local:72,master:12001});
 const begin=ptr(0x600000),end=begin.add(16);
 d.mem.set(begin.addr,kirito);d.mem.set(begin.addr+8,asuna);
 for(const [rva,word] of signatures)d.words.set(base.addr+rva,word);
 const fullSource=(...pointers)=>{
  const arr=ptr(0x620000),header=ptr(0x630000);
  pointers.forEach((p,i)=>d.mem.set(arr.addr+i*8,p));
  d.mem.set(header.addr,arr);d.mem.set(header.addr+8,arr.add(pointers.length*8));
  d.mem.set(header.addr+16,arr.add(pointers.length*8));
  return header;
 };
 const GET={implementation:null,call(){return {toString:()=>JSON.stringify(profile(extra))};}};
 const LOG={implementation:null,call(){}};
 const VERIFY={implementation:null,call(_self,me,code,secret,prior){
  if(hasBackend){
   GET.implementation.call(this,PROFILE_URL,secret,131072);
   LOG.implementation.call(this,
    'v0.5a owned-profile-verified inventoryCount='+(extra?2:1)+' partyCount=1 native-save-unchanged');
  }
 }};
 const ctx={
  console:{log:s=>d.logs.push(s)},rpc:{exports:{}},ptr,
  Memory:{
   alloc:len=>{const addr=d.next;d.next+=Math.max(8,len)+32;return ptr(addr);},
   allocUtf8String:()=>ptr(0x75000000)},
  Module:{getGlobalExportByName:()=>ptr(0x90000000)},
  NativeFunction:function(address){
   if(address.addr===base.addr+0xb2c9d0)
    return argument=>d.chars.get(argument.addr-0x18)?.master??0;
   return ()=>0;
  },
  Process:{arch:'arm64',pointerSize:8,
   attachModuleObserver({onAdded}){
    onAdded({name:'libcocos2dcpp.so',base,size:40330480});
    return {detach(){}};
   }},
  Instruction:{parse:p=>{
   const descriptors={
    [0x11aa360]:['ldp','x21, x22, [x0]'],
    [0x11aa3e8]:['sub','x8, x22, x21'],
    [0x11aa3ec]:['asr','x8, x8, #3'],
    [0x11aa3f0]:['stur','x8, [x29, #-0x80]']
   };
   const [mnemonic,opStr]=descriptors[p.addr-base.addr]||['unknown',''];
   return {mnemonic,opStr};
  }},
  Interceptor:{attach(address,callbacks){
   const h={address:address.addr,callbacks,detached:false,detach(){this.detached=true;}};
   d.handles.push(h);return h;
  }},
  Java:{perform:fn=>fn(),use:name=>{
   if(name==='java.lang.Thread')return {
    currentThread:()=>({getId:()=>({toString:()=> '111'})})};
   if(name==='org.cocos2dx.lib.SaomdStandaloneProfile')
    return {getJson:{overload:()=>GET}};
   if(name==='org.cocos2dx.lib.SaomdStandaloneOwnedProfile')
    return {readOnly:{overload:()=>VERIFY},log:{overload:()=>LOG}};
   throw Error('unexpected original Java class');
  }}
 };
 vm.runInNewContext(assembleR5NativeSource().bundle,ctx,
  {filename:'r5_combined_mock.js'});
 const runProfile=()=>VERIFY.implementation.call({},{
  getString:key=>key==='id'?UUID:''
 },CODE,'unlogged-token',extra?2:1);
 ctx.rpc.exports.init('test');
 const hook=rva=>d.handles.find(h=>h.address===base.addr+rva);
 return {ctx,d,base,kirito,asuna,begin,end,fullSource,runProfile,hook,ptr};
}
test('combined original verifier remains source-only; guarded native hooks attach together',()=>{
 const h=makeHarness();
 assert.equal(h.d.handles.length,4); // 2 Level sites + count + receiver
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().readyForUserApkInstall,false);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().signedOrInstalled,false);
});
test('verified server-owned count ONE derived from ORIGINAL Kirito local71/master11001',()=>{
 const h=makeHarness();h.runProfile();
 const state={context:{x21:h.begin,x22:h.end,x8:h.ptr(16)}};
 h.hook(0x11aa3ec).callbacks.onEnter.call(state);
 assert.equal(state.context.x8.addr,8);
 assert.equal(state.context.x21.addr,h.begin.addr);
 assert.equal(state.context.x22.addr,h.end.addr);
});
test('specific Member Selection receiver displays only owned Kirito in original eligible order',()=>{
 const h=makeHarness();h.runProfile();
 h.hook(0x11aa3ec).callbacks.onEnter.call({
  context:{x21:h.begin,x22:h.end,x8:h.ptr(16)}
 });
 const src=h.fullSource(h.kirito,h.asuna),state={returnAddress:h.base.add(0x11ac6e0)};
 const args=[h.ptr(0),src];
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.notEqual(args[1].addr,src.addr);
 const selectedBegin=args[1].readPointer(),selectedEnd=args[1].add(8).readPointer();
 assert.equal(selectedEnd.addr-selectedBegin.addr,8);
 assert.equal(selectedBegin.readPointer().addr,h.kirito.addr);
 assert.equal(state.r5Storage.array.addr,selectedBegin.addr);
 h.hook(0x11abc4c).callbacks.onLeave.call(state);
 assert.equal(state.r5Storage,null);
});
test('already-assigned starter remains inventory ONE even if Member Selection eligible ZERO',()=>{
 const h=makeHarness();h.runProfile();
 h.hook(0x11aa3ec).callbacks.onEnter.call({
  context:{x21:h.begin,x22:h.end,x8:h.ptr(16)}
 });
 const src=h.fullSource(h.asuna);
 const state={returnAddress:h.base.add(0x11ac6e0)},args=[h.ptr(0),src];
 h.hook(0x11abc4c).callbacks.onEnter.call(state,args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
});
test('missing original successful verification makes scoped selector EMPTY, never 952 fallback',()=>{
 const h=makeHarness({hasBackend:false});h.runProfile();
 const args=[h.ptr(0),h.fullSource(h.kirito,h.asuna)];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11ac6e0)
 },args);
 assert.equal(args[1].readPointer().addr,args[1].add(8).readPointer().addr);
 assert.equal(h.ctx.SAOMDR5CombinedSource.releaseGates().readyForUserApkInstall,false);
});
test('Level display override changes only authenticated pointer/register, not native object storage',()=>{
 const h=makeHarness();h.runProfile();
 h.hook(0x11aa3ec).callbacks.onEnter.call({
  context:{x21:h.begin,x22:h.end,x8:h.ptr(16)}
 });
 const context={context:{x22:h.kirito,x0:h.ptr(70)}};
 h.hook(0x11aed34).callbacks.onEnter.call(context);
 assert.equal(context.context.x0.addr,1);
 assert.equal(h.d.chars.get(h.kirito.addr).local,71);
 const unowned={context:{x22:h.asuna,x0:h.ptr(80)}};
 h.hook(0x11aed34).callbacks.onEnter.call(unowned);
 assert.equal(unowned.context.x0.addr,80);
});
test('receiver from a different original call site remains untouched',()=>{
 const h=makeHarness();h.runProfile();
 const src=h.fullSource(h.kirito,h.asuna),args=[h.ptr(0),src];
 h.hook(0x11abc4c).callbacks.onEnter.call({
  returnAddress:h.base.add(0x11abc00)
 },args);
 assert.equal(args[1].addr,src.addr);
});
test('second legitimately earned character maps to master12001/backend level7',()=>{
 const h=makeHarness({extra:true});h.runProfile();
 const state={context:{x21:h.begin,x22:h.end,x8:h.ptr(16)}};
 h.hook(0x11aa3ec).callbacks.onEnter.call(state);
 assert.equal(state.context.x8.addr,16);
 const level={context:{x25:h.asuna,x0:h.ptr(80)}};
 h.hook(0x11af8d8).callbacks.onEnter.call(level);
 assert.equal(level.context.x0.addr,7);
});
