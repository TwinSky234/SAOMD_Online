const {test}=require('node:test'),assert=require('node:assert/strict');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
const source=fs.readFileSync(path.join(__dirname,'../client/scout_live.js'),'utf8');
function setup(){
 const memory=new Map(),hooks=new Map(),events=[],requests=[],emits=[];let next=10000,receiver,disposed=0;
 class P{constructor(n){this.n=n}add(n){return new P(this.n+n)}sub(p){return new P(this.n-p.n)}toInt32(){return this.n}
 writeByteArray(){}writeU64(n){memory.set(this.n,n)}writeS32(n){memory.set(this.n,n)}writeU32(n){memory.set(this.n,n)}
 writePointer(p){memory.set(this.n,p)}readPointer(){return memory.get(this.n)}}
 const alloc=n=>{const p=new P(next);next+=n+32;return p},api=new P(1000);
 const local={id:7,master_character_id:36011,level:100};
 const item={id:7,user_data_id:7,master_data_id:36011,master_character_id:36011,level:100};
 const fixture={native_response:{data:{items:[item],remain_resource:9975}},requestKey:'draw-key',drawId:'result',replayed:false};
 const context={ptr:n=>new P(n),Memory:{alloc,allocUtf8String:s=>alloc(s.length+1)},
 recv:(type,callback)=>{receiver=callback;return {wait(){}}},
 send:e=>{events.push(e);if(e.event==='scout-live-request'){requests.push(e);receiver({ok:true,result:e.action==='init'?{balance:10000,poolCount:896}:e.action==='draw'?fixture:{acknowledged:true}})}},
 SAOMDNativePlayerState:{create:()=>({capture:()=>({characters:[{...local}],gameApiDiamonds:memory.get(1000+0x620)||0})})},
 SAOMDNativeCodec:{create:()=>({})},SAOMDNativeScoutResult:{create:()=>({parse:()=>{
 const vector=alloc(24);[0,8,16].forEach(o=>vector.add(o).writePointer(new P(9000+o)));
 return {vector,dispose(){disposed++}}}})},
 SAOMDScoutArtFix:{install:()=>({begin(){},dispose(){}})},
 Interceptor:{attach:(address,callback)=>{hooks.set(address.n,callback);return {detach(){}}}},
 NativeFunction:function(address){assert.equal(address.n,0xdd8f04);return (u,n,r,success)=>emits.push({success,balance:memory.get(r.n+0x20)})}};
 vm.createContext(context);vm.runInContext(source,context);
 return {live:context.SAOMDScoutLive.create(new P(0)),api,fixture,events,requests,emits,hooks,P,memory,disposed:()=>disposed};
}
test('live draw syncs balance, emits prepared result then acknowledges without character hydration',()=>{
 const s=setup();s.live.refresh(s.api);s.live.run(s.api,555001,1,2,0,0,0);
 assert.deepEqual(s.requests.map(r=>r.action),['init','draw','ack']);
 assert.equal(s.memory.get(1000+0x620),9975);assert.equal(s.emits[0].success,1);assert.equal(s.disposed(),1);
 assert.equal(s.events.at(-1).localCharactersUnchanged,true);
});
test('foreign prepared identity fails and is not acknowledged',()=>{
 const s=setup();s.live.refresh(s.api);s.fixture.native_response.data.items[0].user_data_id=8;
 s.live.run(s.api,555001,1,2,0,0,0);
 assert.equal(s.requests.some(r=>r.action==='ack'),false);
 assert.deepEqual(s.emits.map(e=>e.success),[0]);assert.equal(s.memory.get(1000+0x620),10000);
});
test('wallet offline override applies only after initialization at verified wallet callers',()=>{
 const s=setup(),hook=s.hooks.get(0xba3f5c);let replaced=0;
 const frame={returnAddress:new s.P(0x117bb1c)},value={replace(){replaced++}};
 hook.onEnter.call(frame);hook.onLeave.call(frame,value);assert.equal(replaced,0);
 s.live.refresh(s.api);hook.onEnter.call(frame);hook.onLeave.call(frame,value);assert.equal(replaced,1);
 frame.returnAddress=new s.P(0xb23908);hook.onEnter.call(frame);hook.onLeave.call(frame,value);assert.equal(replaced,1);
});
