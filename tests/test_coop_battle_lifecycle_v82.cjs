const test=require('node:test'),assert=require('node:assert/strict');
const {retainedCoopFormation}=require('../client/experimental/coop_battle_lifecycle_v82.js');
const saved={api:'same-api',wire:'100000001',quest:4202021,id:2,members:[20,8,10,0,0,0],at:1000};
const now={...saved,at:2000,owned:true};
test('return uses the exact retained team only for a missing same-session selection',()=>{
 assert.equal(retainedCoopFormation(saved,now,{valid:false}),2);
 assert.equal(retainedCoopFormation(saved,now,{valid:true}),null);
 for(const patch of [{api:'other'},{wire:'100000000'},{quest:4202022},{at:999},{at:901001},{members:[4,2,3,0,0,0]},{owned:false}])
  assert.equal(retainedCoopFormation(saved,{...now,...patch},{valid:false}),null);
});


test('actual lifecycle hooks retain and restore an existing same-session formation without editing members',()=>{
 const {installCoopBattleLifecycle}=require('../client/experimental/coop_battle_lifecycle_v82.js');
 const base=0x10000000,heap=0x50000000,b=Buffer.alloc(65536),pins=new Map([[0xdd8968,0xa9be4ff4],[0xc9b2c4,0xa9bd57f6],[0xc9f5e0,0xa9bc5ff8],[0xc98680,0xa9bd57f6],[0xf9275c,0xa9ba6ffc],[0xc9b38c,0xa9ba6ffc],[0x12bb54c,0x6db923e9],[0xb858e4,0xa9ba6ffc],[0xb8517c,0xa9be4ff4]]),hooks=new Map(),events=[];
 let selected=2,wire='100000001',cursor=heap,packetType=0x43;
 class P{
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}sub(p){return new P(this.n-p.n);}equals(p){return this.n===p.n;}isNull(){return this.n===0;}compare(p){return Math.sign(this.n-p.n);}toString(){return '0x'+this.n.toString(16);}
  readU32(){return pins.get(this.n-base)??b.readUInt32LE(this.n-heap);}writeU32(v){b.writeUInt32LE(v,this.n-heap);}
  readU8(){return b.readUInt8(this.n-heap);}writeU8(v){b.writeUInt8(v,this.n-heap);}
  readU64(){return this.n===base+0x2676500?BigInt(wire):b.readBigUInt64LE(this.n-heap);}writeU64(v){b.writeBigUInt64LE(BigInt(v),this.n-heap);}
  readPointer(){return new P(Number(this.readU64()));}writePointer(p){this.writeU64(p.n);}
 }
 const alloc=n=>{const p=new P(cursor);cursor+=n;return p;};
 const api=alloc(0x1000),ctx=alloc(0x1000),owner=alloc(0x1000),user=alloc(0x100),f=alloc(0x28),c=alloc(0x100);
 api.add(0x60).writePointer(user);api.add(0x80).writeU64(1);user.add(0x90).writeU32(2);
 f.writeU32(2);f.add(8).writeU64(1);f.add(0x10).writeU32(20);c.add(0x10).writeU32(20);c.add(0x68).writeU64(1);
 owner.add(0x334).writeU32(4202021);owner.add(0x483).writeU8(3);owner.add(0x1b8).writeU32(15);
 const env={Memory:{alloc},uint64:v=>BigInt(v),Process:{arch:'arm64',findRangeByAddress:p=>p.n>=heap&&p.n<heap+b.length?{base:new P(heap),size:b.length,protection:'rw-'}:null},
  NativeFunction:function(p){return (...args)=>{
   switch(p.n-base){case 0xdd8968:api.add(0xb8).writePointer(new P(0));return;case 0xc9b2c4:args[0].add(0x483).writeU8(args[1]);return;case 0xc9519c:return packetType;case 0xc951a4:return args[0].readPointer().readU64();case 0xc98680:assert.equal(args[1].readU8(),2);args[0].writeU64(args[2].readU64());return;case 0xdce210:return api;case 0xd5c188:return ctx;case 0xd71a6c:return selected;case 0xb2c9d0:return 4202021;
    case 0xddac2c:return args[1]===2?f:new P(0);case 0xdddf70:return args[1]===20?c:new P(0);case 0xb2e55c:selected=args[1];return;case 0xb8517c:return new P(0);}
  };},Interceptor:{attach(p,h){hooks.set(p.n-base,h);return {detach(){}};}}};
 const adapter=installCoopBattleLifecycle({name:'libcocos2dcpp.so',size:40330504,base:new P(base)},env,(event,data)=>events.push({event,...data}));
 const oldForm=Buffer.from(b.subarray(f.n-heap,f.n-heap+0x28)),oldChar=Buffer.from(b.subarray(c.n-heap,c.n-heap+0x100));
 hooks.get(0xc9b38c).onEnter([owner]);
 const engine=alloc(0x300),actor=alloc(8),vtable=alloc(0x20);actor.writePointer(vtable);vtable.add(0x18).writePointer(new P(base+0x123456));
 const packet=alloc(8);packet.writeU64(1);ctx.add(0x2d1).writeU8(1);
 const send=(owner,packet)=>adapter.translateBattleSender(owner,packet);send(owner,packet);assert.equal(packet.readU64().toString(),'100000001');
 assert.equal(api.add(0x80).readU64().toString(),'1','native inventory identity unchanged');
 packet.writeU64(100000000);send(owner,packet);assert.equal(packet.readU64().toString(),'100000000','peer-target identity untouched');
 packet.writeU64(1);send(engine,packet);assert.equal(packet.readU64().toString(),'1','another network owner untouched');
 ctx.add(0x2d1).writeU8(0);send(owner,packet);assert.equal(packet.readU64().toString(),'1','outside battle untouched');ctx.add(0x2d1).writeU8(1);
 owner.add(0x1b8).writeU32(0);send(owner,packet);assert.equal(packet.readU64().toString(),'1','disconnected owner untouched');owner.add(0x1b8).writeU32(15);
 assert.ok(events.some(e=>e.event==='coop-battle-sender-identity-translated'&&e.confirmed));
 const event=alloc(0x28),payload=alloc(16),message=alloc(8);event.add(0x20).writePointer(payload);payload.add(8).writePointer(message);message.writePointer(packet);
 const ack=hooks.get(0xc9f5e0),receive={};packet.writeU64(100000001);ack.onEnter.call(receive,[owner,event]);assert.equal(packet.readU64(),1n,'self loading acknowledgement aliases only at native receive boundary');
 packet.writeU64(100000000);ack.onEnter.call({},[owner,event]);assert.equal(packet.readU64(),100000000n,'remote ready ID preserved');
 packet.writeU64(100000001);packetType=0x44;ack.onEnter.call({},[owner,event]);assert.equal(packet.readU64(),100000001n,'global start and other packet types preserved');packetType=0x43;
 payload.writeU8(1);ack.onEnter.call({},[owner,event]);assert.equal(packet.readU64(),100000001n,'non-network events preserved');payload.writeU8(0);
 ack.onEnter.call({},[engine,event]);assert.equal(packet.readU64(),100000001n,'foreign party preserved');

 const beforeTrace=Buffer.from(b),registration={returnAddress:new P(base+0xe83678)};
 hooks.get(0xb858e4).onEnter.call(registration,[engine,new P(1),actor]);hooks.get(0xb858e4).onLeave.call(registration);
 assert.deepEqual(b,beforeTrace,'actor diagnostics do not mutate the map or actors');
 assert.ok(events.some(e=>e.event==='coop-battle-actor-register-enter'&&e.caller==='0xe83678'&&e.incoming.typeMethod==='0x123456'));
 selected=0;user.add(0x90).writeU32(0);hooks.get(0x12bb54c).onEnter();
 assert.equal(selected,2);assert.equal(user.add(0x90).readU32(),2);assert.ok(events.some(e=>e.event==='coop-return-formation-selection-recovered'));
 assert.deepEqual(b.subarray(f.n-heap,f.n-heap+0x28),oldForm);assert.deepEqual(b.subarray(c.n-heap,c.n-heap+0x100),oldChar);
 // Result repair must retain proof until Town has initialized.
 selected=0;user.add(0x90).writeU32(0);const townHook=hooks.get(0xf9275c),invocation={};
 townHook.onEnter.call(invocation);assert.equal(selected,2);assert.equal(user.add(0x90).readU32(),2);
 owner.add(0x1b8).writeU32(1);owner.add(0x298).writeU8(9);townHook.onLeave.call(invocation);assert.equal(owner.add(0x483).readU8(),0);owner.add(0x1b8).writeU32(15);owner.add(0x483).writeU8(3);selected=0;user.add(0x90).writeU32(0);townHook.onEnter.call({});assert.equal(selected,0,'consumed capture cannot be replayed');
 // Give Up bypasses result processing entirely; raw UserInfo can be invalid
 // while the protected selected-formation getter still returns the right team.
 selected=2;hooks.get(0xc9b38c).onEnter([owner]);user.add(0x90).writeU32(0);
 townHook.onEnter.call(invocation);assert.equal(selected,2);assert.equal(user.add(0x90).readU32(),2);
 assert.ok(events.some(e=>e.event==='coop-return-formation-selection-recovered'&&e.route==='town-return'&&e.from===2&&e.userFrom===0));
 owner.add(0x1b8).writeU32(1);owner.add(0x298).writeU8(9);townHook.onLeave.call(invocation);owner.add(0x1b8).writeU32(15);owner.add(0x483).writeU8(3);

 selected=2;hooks.get(0xc9b38c).onEnter([owner]);selected=0;wire='100000000';hooks.get(0x12bb54c).onEnter();assert.equal(selected,0,'another mapped account cannot inherit the selection');
 wire='100000001';selected=2;user.add(0x90).writeU32(2);
 const model=alloc(0xc0);model.add(0x28).writeU64(1);model.add(0x30).writeU8(3);model.add(0x80).writeU32(4202021);api.add(0xb8).writePointer(model);
 hooks.get(0xc9b38c).onEnter([owner]);townHook.onEnter.call(invocation);townHook.onLeave.call(invocation);
 assert.equal(api.add(0xb8).readPointer().n,model.n,'joined party must not be retired');
 owner.add(0x1b8).writeU32(1);owner.add(0x298).writeU8(9);
 const foreign=alloc(0xc0);api.add(0xb8).writePointer(foreign);assert.equal(adapter.finishReturnedSession(owner),false,'replacement model is never freed');assert.equal(api.add(0xb8).readPointer().n,foreign.n);
 api.add(0xb8).writePointer(model);assert.equal(adapter.finishReturnedSession(owner),true);assert.equal(api.add(0xb8).readPointer().isNull(),true);assert.equal(owner.add(0x483).readU8(),0);
 assert.deepEqual(b.subarray(f.n-heap,f.n-heap+0x28),oldForm);assert.deepEqual(b.subarray(c.n-heap,c.n-heap+0x100),oldChar);

});
