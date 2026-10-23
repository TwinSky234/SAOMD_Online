const test=require('node:test'),assert=require('node:assert/strict');
const {retainedCoopFormation}=require('../client/experimental/coop_battle_lifecycle_v87.js');
const saved={api:'same-api',wire:'100000001',quest:4022008,id:2,members:[20,8,10,0,0,0],at:1000};
const now={...saved,at:2000,owned:true};

test('one-shot connection is rearmed only after validated retirement, without discarding a new join',()=>{
 const {rearmEndedCoop}=require('../client/experimental/coop_battle_lifecycle_v87.js');
 const values=new Map([[0x1b8,1],[0x298,9],[0x483,0]]),calls=[];
 const owner={add:n=>({readU32:()=>values.get(n),readU8:()=>values.get(n)})};
 const row={owner,kind:'party',ready:true,requested:true},base={add:n=>n};
 let canRetire=false;
 const env={SAOMDCoopBattleLifecycle:{finishReturnedSession:p=>{assert.equal(p,owner);return canRetire;}},
  SAOMDQuestCoopDirectory:{partyRetire(){assert.fail('new join must not be discarded again');}}};
 const tick={retire:p=>calls.push(['retire',p]),track:(p,v)=>{calls.push(['track',p,v]);return 1;}};
 const report=e=>calls.push(e);
 assert.equal(rearmEndedCoop(row,env,base,tick,report),false);assert.equal(row.requested,true);assert.deepEqual(calls,[]);
 canRetire=true;
 assert.equal(rearmEndedCoop(row,env,base,tick,report),true);assert.equal(row.requested,false);
 assert.deepEqual(calls,[['retire',owner],['track',owner,0x2278718],'ended-party-request-rearmed']);
 assert.equal(rearmEndedCoop(row,env,base,tick,report),false);
 for(const patch of [{kind:'town'},{ready:false},{requested:false}])
  assert.equal(rearmEndedCoop({...row,requested:true,...patch},env,base,tick,report),false);
});
test('return uses the exact retained team only for a missing same-session selection',()=>{
 assert.equal(retainedCoopFormation(saved,now,{valid:false}),2);
 assert.equal(retainedCoopFormation(saved,now,{valid:true}),null);
 for(const patch of [{api:'other'},{wire:'100000000'},{quest:4202022},{at:999},{at:901001},{members:[4,2,3,0,0,0]},{owned:false}])
  assert.equal(retainedCoopFormation(saved,{...now,...patch},{valid:false}),null);
});


test('actual lifecycle hooks retain and restore an existing same-session formation without editing members',()=>{
 const {installCoopBattleLifecycle}=require('../client/experimental/coop_battle_lifecycle_v87.js');
 const base=0x10000000,heap=0x50000000,b=Buffer.alloc(65536),pins=new Map([[0xdd3c48,0xa9bc5ff8],[0xde5110,0xa9ba6ffc],[0xc9af44,0xa9be4ff4],[0xb42dfc,0xa9bd57f6],[0xdd8968,0xa9be4ff4],[0xc9b2c4,0xa9bd57f6],[0xc98680,0xa9bd57f6],[0xf9275c,0xa9ba6ffc],[0xc9b38c,0xa9ba6ffc],[0x12bb54c,0x6db923e9],[0xb858e4,0xa9ba6ffc],[0xb8517c,0xa9be4ff4]]),hooks=new Map(),events=[];
 let selected=2,wire='100000001',cursor=heap,validOne=false;
 class P{
  constructor(n){this.n=n;}toInt32(){return this.n|0;}add(n){return new P(this.n+n);}sub(p){return new P(this.n-p.n);}equals(p){return this.n===p.n;}isNull(){return this.n===0;}compare(p){return Math.sign(this.n-p.n);}toString(){return '0x'+this.n.toString(16);}
  readU32(){return pins.get(this.n-base)??b.readUInt32LE(this.n-heap);}writeU32(v){b.writeUInt32LE(v,this.n-heap);}
  readU8(){return b.readUInt8(this.n-heap);}writeU8(v){b.writeUInt8(v,this.n-heap);}
  readU64(){return this.n===base+0x2676500?BigInt(wire):b.readBigUInt64LE(this.n-heap);}writeU64(v){b.writeBigUInt64LE(BigInt(v),this.n-heap);}
  readPointer(){return new P(Number(this.readU64()));}writePointer(p){this.writeU64(p.n);}
 }
 const alloc=n=>{const p=new P(cursor);cursor+=n;return p;};
 const extraForm=alloc(0x28);extraForm.writeU32(1);extraForm.add(8).writeU64(1);extraForm.add(0x10).writeU32(20);
 const api=alloc(0x1000),ctx=alloc(0x1000),owner=alloc(0x1000),user=alloc(0x100),f=alloc(0x28),c=alloc(0x100);
 api.add(0x60).writePointer(user);api.add(0x80).writeU64(1);user.add(0x90).writeU32(2);
 f.writeU32(2);f.add(8).writeU64(1);f.add(0x10).writeU32(20);c.add(0x10).writeU32(20);c.add(0x68).writeU64(1);
 owner.add(0x338).writeU8(1);owner.add(0x334).writeU32(4022008);owner.add(0x483).writeU8(3);owner.add(0x1b8).writeU32(15);
 const level=alloc(8);level.writeU32(4022008);level.add(4).writeU8(require('../client/experimental/coop_catalog_v87.json').approved.find(r=>r[0]===4022008)[1][0]);
 const env={SAOMDCoopCatalogPolicy:require('../client/experimental/coop_catalog_policy_v87.js').createCoopCatalogPolicy(require('../client/experimental/coop_catalog_v87.json')),Memory:{alloc,allocUtf8String:s=>{const p=alloc(s.length+1);Buffer.from(s+'\0').copy(b,p.n-heap);return p;}},uint64:v=>BigInt(v),Process:{arch:'arm64',findRangeByAddress:p=>p.n>=heap&&p.n<heap+b.length?{base:new P(heap),size:b.length,protection:'rw-'}:null},
  NativeFunction:function(p){return (...args)=>{
   switch(p.n-base){case 0xdd3c48:return level;case 0xc9af44:args[0].add(0x324).writeU8(args[1]);return;case 0xb42dfc:args[0].writeU64(0);args[0].add(8).writeU64(0);args[0].add(16).writeU64(0);return;case 0xdd8968:api.add(0xb8).writePointer(new P(0));return;case 0xc9b2c4:args[0].add(0x483).writeU8(args[1]);return;case 0xc951a4:return args[0].readPointer().readU64();case 0xc98680:assert.equal(args[1].readU8(),2);args[0].writeU64(args[2].readU64());return;case 0xdce210:return api;case 0xd5c188:return ctx;case 0xd71a6c:return selected;case 0xb2c9d0:return 4022008;
    case 0xddac2c:return args[1]===2?f:args[1]===1&&validOne?extraForm:new P(0);case 0xdddf70:return args[1]===20?c:new P(0);case 0xb2e55c:selected=args[1];return;case 0xb8517c:return new P(0);}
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
 townHook.onLeave.call(invocation);selected=0;user.add(0x90).writeU32(0);townHook.onEnter.call({});assert.equal(selected,0,'consumed capture cannot be replayed');
 // Give Up bypasses result processing entirely; raw UserInfo can be invalid
 // while the protected selected-formation getter still returns the right team.
 selected=2;hooks.get(0xc9b38c).onEnter([owner]);user.add(0x90).writeU32(0);
 townHook.onEnter.call(invocation);assert.equal(selected,2);assert.equal(user.add(0x90).readU32(),2);
 assert.ok(events.some(e=>e.event==='coop-return-formation-selection-recovered'&&e.route==='town-return'&&e.from===2&&e.userFrom===0));
 townHook.onLeave.call(invocation);

 selected=2;hooks.get(0xc9b38c).onEnter([owner]);selected=0;wire='100000000';hooks.get(0x12bb54c).onEnter();assert.equal(selected,0,'another mapped account cannot inherit the selection');
 assert.deepEqual([...hooks.keys()].sort(),[0xc9b38c,0x12bb54c,0xf9275c,0xb858e4,0xde5110].sort(),'only the scoped original create API interceptor is added');
 wire='100000001';selected=2;user.add(0x90).writeU32(2);
 const model=alloc(0xe0);model.add(0x28).writeU64(1);model.add(0x30).writeU8(3);model.add(0x80).writeU32(4022008);api.add(0xb8).writePointer(model);
 hooks.get(0xc9b38c).onEnter([owner]);
 owner.add(0x1b8).writeU32(1);owner.add(0x298).writeU8(9);
 assert.equal(adapter.finishReturnedSession(owner),false,'result alone or a disconnect does not prove Town returned');
 townHook.onEnter.call(invocation);townHook.onLeave.call(invocation);
 assert.equal(api.add(0xb8).readPointer().n,model.n,'Town initialization must not clear the session model');
 assert.equal(owner.add(0x483).readU8(),3,'Town initialization must not reset phase');
 const afterTown=Buffer.from(b);
 owner.add(0x1b8).writeU32(15);assert.equal(adapter.finishReturnedSession(owner),false,'connected session preserved');owner.add(0x1b8).writeU32(1);
 owner.add(0x3b8).writeU64(1);assert.equal(adapter.finishReturnedSession(owner),false,'populated party slot preserved');owner.add(0x3b8).writeU64(0);
 owner.add(0x2d0).writePointer(actor);assert.equal(adapter.finishReturnedSession(owner),false,'remaining actors preserved');owner.add(0x2d0).writePointer(new P(0));
 const foreign=alloc(0xe0);api.add(0xb8).writePointer(foreign);assert.equal(adapter.finishReturnedSession(owner),false,'replacement model preserved');api.add(0xb8).writePointer(model);
 model.add(0x30).writeU8(1);assert.equal(adapter.finishReturnedSession(owner),false,'open host preserved');model.add(0x30).writeU8(3);
 wire='100000000';assert.equal(adapter.finishReturnedSession(owner),false,'different mapped account preserved');wire='100000001';
 f.add(0x14).writeU32(8);assert.equal(adapter.finishReturnedSession(owner),false,'changed formation preserved');f.add(0x14).writeU32(0);
 api.add(0x80).writeU64(2);assert.equal(adapter.finishReturnedSession(owner),false,'different native account preserved');api.add(0x80).writeU64(1);
 assert.equal(adapter.finishReturnedSession(engine),false,'different network owner preserved');
 const beforeCleanForm=Buffer.from(b.subarray(f.n-heap,f.n-heap+0x28)),beforeCleanChar=Buffer.from(b.subarray(c.n-heap,c.n-heap+0x100));
 const previousSelected=selected,previousUser=user.add(0x90).readU32();
 assert.equal(adapter.finishReturnedSession(owner),true,'next original profile request may retire this exact ended session');
 assert.equal(api.add(0xb8).readPointer().isNull(),true);assert.equal(owner.add(0x483).readU8(),0);
 assert.equal(selected,previousSelected);assert.equal(user.add(0x90).readU32(),previousUser);
 assert.deepEqual(b.subarray(f.n-heap,f.n-heap+0x28),beforeCleanForm);assert.deepEqual(b.subarray(c.n-heap,c.n-heap+0x100),beforeCleanChar);
 assert.equal(adapter.finishReturnedSession(owner),false,'retirement proof is consumed');
 // Guest completion has no host model to destroy.
 owner.add(0x1b8).writeU32(15);owner.add(0x483).writeU8(3);hooks.get(0xc9b38c).onEnter([owner]);
 townHook.onEnter.call(invocation);townHook.onLeave.call(invocation);owner.add(0x1b8).writeU32(1);
 assert.equal(adapter.finishReturnedSession(owner),true,'guest with empty ended record can rearm');
 assert.equal(events.filter(e=>e.event==='coop-return-ended-session-retired').length,2);

 // A newly requested connection is distinct from merely rearming the adapter.
 let acceptedRole=null;
 env.SAOMDPrivateCoopResume=(p,role,prepare)=>{assert.equal(p.n,owner.n);acceptedRole=role;prepare();return true;};
 assert.equal(adapter.resumeRequestedSession(api,4750001,0),false);
 assert.equal(adapter.resumeRequestedSession(engine,4022008,0),false);
 owner.add(0x322).writeU8(0);
 assert.equal(adapter.resumeRequestedSession(api,4202021,0),true);assert.equal(acceptedRole,0);assert.equal(owner.add(0x324).readU8(),2);
 assert.equal(adapter.resumeRequestedSession(api,4022008,0),false,'request consumes retired proof');
 // Preserve formation 2 even when result/profile reconstruction returns a valid 1.
 owner.add(0x1b8).writeU32(15);owner.add(0x483).writeU8(3);selected=2;user.add(0x90).writeU32(2);
 hooks.get(0xc9b38c).onEnter([owner]);validOne=true;user.add(0x90).writeU32(1);
 const unchangedOther=Buffer.from(b.subarray(extraForm.n-heap,extraForm.n-heap+0x28));
 townHook.onEnter.call(invocation);assert.equal(selected,2);assert.equal(user.add(0x90).readU32(),2,'profile must retain actual pre-quest selection, never default to 1');
 assert.deepEqual(b.subarray(extraForm.n-heap,extraForm.n-heap+0x28),unchangedOther,'other formation members unchanged');
 townHook.onLeave.call(invocation);owner.add(0x1b8).writeU32(1);
 assert.equal(adapter.finishReturnedSession(owner),true);
 const create=hooks.get(0xde5110),request={returnAddress:new P(base+0xd9bb54)};
 create.onEnter.call(request,[api,new P(4022008)]);create.onLeave.call(request);
 assert.equal(acceptedRole,1);assert.equal(owner.add(0x322).readU8(),1,'new explicit create intent selects host room mode');
 assert.equal(owner.add(0x324).readU8(),2);assert.equal(owner.add(0x2a0).readU64(),0n,'new host room uses original number generation');
 // A user-selected different valid team is not replaced by an older capture.
 owner.add(0x1b8).writeU32(15);owner.add(0x483).writeU8(3);hooks.get(0xc9b38c).onEnter([owner]);selected=1;user.add(0x90).writeU32(1);
 townHook.onEnter.call({});assert.equal(selected,1);assert.equal(user.add(0x90).readU32(),1);

});


test('explicit repeat request uses the deferred original create/join role and rejects active rooms',()=>{
 const {requestPrivateCoopResume}=require('../client/experimental/coop_battle_lifecycle_v87.js');
 for(const role of [0,1]){
  const calls=[],owner={add:n=>({readU32:()=>n===0x1b8?1:0,readU8:()=>n===0x298?9:0})};
  const row={owner,kind:'party',ready:true,requested:false};let resume;
  const tick={retire:()=>calls.push('retire'),track:()=>1,requestRole:(p,r)=>{calls.push(r);return 1;}};
  const env={SAOMDQuestCoopDirectory:{deferPartyStart(p,pause,cb){assert.equal(p,owner);pause();resume=cb;}}};
  assert.equal(requestPrivateCoopResume(row,role,()=>calls.push('prepare'),env,{add:n=>n},tick,e=>calls.push(e)),true);
  assert.deepEqual(calls,['prepare','retire']);assert.equal(row.requested,true);
  resume(role===0?'join':'create');assert.deepEqual(calls,['prepare','retire',role,'coop-next-session-frame-request-accepted']);
  assert.equal(requestPrivateCoopResume(row,role,()=>assert.fail(),env,{},tick,()=>{}),false);
 }
});
