const test=require('node:test'),assert=require('node:assert/strict');
const {installLocalPartySelection}=require('../client/experimental/local_party_selection_v86.js');
function fixture(){
 const base=0x10000000,heap=0x50000000,bytes=Buffer.alloc(8192),files=new Map(),hooks=new Map(),events=[];
 const pins=new Map([[0xddc688,0xa9bc5ff8],[0xd71a6c,0xa9be4ff4],[0xddac2c,0xa94fa809],[0xcd30d0,0x2a1f03e2]]);
 let current=1,wire='100000001',owner=1;
 class P{
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}isNull(){return this.n===0;}equals(p){return this.n===p.n;}compare(p){return Math.sign(this.n-p.n);}toInt32(){return this.n|0;}
  readU32(){return pins.get(this.n-base)??bytes.readUInt32LE(this.n-heap);}writeU32(n){bytes.writeUInt32LE(n,this.n-heap);}
  readU64(){return bytes.readBigUInt64LE(this.n-heap);}writeU64(n){bytes.writeBigUInt64LE(BigInt(n),this.n-heap);}readPointer(){return new P(Number(this.readU64()));}
 }
 const api=new P(heap),ctx=new P(heap+0x400),user=new P(heap+0x800),f1=new P(heap+0xa00),f2=new P(heap+0xb00),char=new P(heap+0xc00);
 api.add(0x60).writeU64(user.n);api.add(0x80).writeU64(1);user.add(0x90).writeU32(1);
 for(const [id,f]of [[1,f1],[2,f2]]){f.writeU32(id);f.add(8).writeU64(1);f.add(0x10).writeU32(20);}
 char.add(0x10).writeU32(20);char.add(0x68).writeU64(1);
 const env={Process:{arch:'arm64',getModuleByName:()=>({getExportByName:()=>new P(0x3333)}),findRangeByAddress:p=>p.n>=heap&&p.n<heap+bytes.length?{base:new P(heap),size:bytes.length,protection:'rw-'}:null},
  NativeFunction:function(p){return (...args)=>{
   if(p.n===0x3333)return BigInt(wire);
   switch(p.n-base){case 0xdce210:return api;case 0xd5c188:return ctx;case 0xddac2c:return args[1]===1?f1:args[1]===2?f2:new P(0);case 0xdddf70:return args[1]===20?char:new P(0);case 0xd71a6c:return current;case 0xb2e55c:current=args[1];return;}
  };},Interceptor:{attach(p,h){hooks.set(p.n-base,h);return {}; }},
  File:class{constructor(path,mode){this.path=path;this.mode=mode;if(mode==='r'&&!files.has(path))throw Error('No such file');}readText(n){return files.get(this.path).slice(0,n);}write(s){files.set(this.path,s);}flush(){}close(){}}
 };
 const install=options=>installLocalPartySelection({name:'libcocos2dcpp.so',size:40330504,base:new P(base)},env,options,(event,data)=>events.push({event,...data}));
 return {install,files,bytes,events,api,ctx,user,f1,f2,char,choice(id,caller=0xcd30d8){current=id;const h=hooks.get(0xddc688),inv={returnAddress:new P(base+caller)};h.onEnter.call(inv,[api,new P(id)]);h.onLeave.call(inv);},get current(){return current;},set current(n){current=n;user.add(0x90).writeU32(n);},set wire(n){wire=n;},set owner(n){owner=n;api.add(0x80).writeU64(n);}};
}
const seed={seedWire:'100000001',seedId:2};
test('confirmed choice survives reload without editing formation or character records',()=>{
 const f=fixture(),members=Buffer.from(f.bytes.subarray(0xa00,0xd00));
 assert.equal(f.install(seed).restore(),true);assert.equal(f.current,2);assert.equal(f.user.add(0x90).readU32(),2);
 f.current=1;assert.equal(f.install(seed).restore(),true);assert.equal(f.current,2);
 assert.deepEqual(f.bytes.subarray(0xa00,0xd00),members);assert.equal(f.api.add(0x80).readU64(),1n);
});
test('later explicit choice replaces seed and is retained by next process',()=>{
 const f=fixture();f.install(seed).restore();f.choice(1);f.current=2;
 f.install(seed).restore();assert.equal(f.current,1);
 assert.ok(f.events.some(e=>e.event==='local-party-explicit-choice-saved'&&e.id===1));
});
test('a default-selection call outside the original UI cannot overwrite the choice',()=>{
 const f=fixture();f.install(seed).restore();f.choice(1,0x123456);f.install(seed).restore();assert.equal(f.current,2);
});
test('another account never inherits the confirmed seed or stored selection',()=>{
 const f=fixture();f.install(seed).restore();f.wire='100000000';f.current=1;
 assert.equal(f.install(seed).restore(),false);assert.equal(f.current,1);assert.equal(f.files.size,1);
 f.choice(1);assert.equal(f.files.size,2);f.wire='100000001';f.install(seed).restore();assert.equal(f.current,2);
});
test('unready auth, foreign ownership and nonexistent formation fail without changes',()=>{
 for(const setup of [f=>f.wire='0',f=>f.owner=2,f=>f.f2.add(8).writeU64(2),f=>f.char.add(0x68).writeU64(2),f=>f.f2.add(0x10).writeU32(999)]){
  const f=fixture();setup(f);const before=Buffer.from(f.bytes);assert.equal(f.install(seed).restore(),false);assert.deepEqual(f.bytes,before);assert.equal(f.files.size,0);
 }
});
test('malformed, foreign-account and oversized files are preserved and rejected',()=>{
 for(const raw of ['{bad',JSON.stringify({version:1,wire:'100000000',id:2}),' '.repeat(1025),JSON.stringify({version:1,wire:'100000001',id:9000})]){
  const f=fixture(),path='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/selected-party-100000001.json';f.files.set(path,raw);
  assert.equal(f.install(seed).restore(),false);assert.equal(f.current,1);assert.equal(f.files.get(path),raw);
 }
});
