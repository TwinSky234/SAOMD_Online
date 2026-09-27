const {test}=require('node:test'),assert=require('node:assert/strict');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
const source=fs.readFileSync(path.join(__dirname,'../client/scout_live.js'),'utf8');
function setup(){
 const memory=new Map(),hooks=new Map(),events=[],requests=[],emits=[],nativeUpdates=[];let next=10000,receiver,disposed=0;
 class P{constructor(n){this.n=n}add(n){return new P(this.n+n)}sub(p){return new P(this.n-p.n)}toInt32(){return this.n}
 writeByteArray(){}writeU64(n){memory.set(this.n,n)}writeS32(n){memory.set(this.n,n)}writeU32(n){memory.set(this.n,n)}
 writePointer(p){memory.set(this.n,p)}readPointer(){return memory.get(this.n)}}
 const alloc=n=>{const p=new P(next);next+=n+32;return p},api=new P(1000);
 const local={id:7,master_character_id:36011,level:100};
 const item={id:7,user_data_id:7,master_data_id:36011,master_character_id:36011,level:100};
 const fixture={native_response:{data:{items:[item],remain_resource:9975}},requestKey:'draw-key',drawId:'result',replayed:false,backendBannerId:'personal-client555'};
 const context={ptr:n=>new P(n),Memory:{alloc,allocUtf8String:s=>alloc(s.length+1)},
 recv:(type,callback)=>{receiver=callback;return {wait(){}}},
 send:e=>{events.push(e);if(e.event==='scout-live-request'){requests.push(e);receiver({ok:true,result:e.action==='init'?{balance:10000,poolCount:896,syncedCharacters:1,addedCharacters:0,serverInventoryCount:1,historicalCapabilities:(context._historical||[]).map(c=>({...c,releaseWindow:c.releaseWindow||{startsAt:0,endsAt:2147483647}}))}:e.action==='draw'?fixture:{acknowledged:true}})}},
 SAOMDNativePlayerState:{create:()=>({capture:()=>({characters:[{...local}],gameApiDiamonds:memory.get(1000+0x620)||0})})},
 SAOMDNativeCodec:{create:()=>({})},SAOMDNativeScoutResult:{create:()=>({parse:()=>{
 const vector=alloc(24);[0,8,16].forEach(o=>vector.add(o).writePointer(new P(9000+o)));
 return {vector,dispose(){disposed++}}}})},
 SAOMDScoutArtFix:{install:()=>({begin(){},dispose(){}})},
 Interceptor:{attach:(address,callback)=>{hooks.set(address.n,callback);return {detach(){}}}},
 NativeFunction:function(address){assert.equal(address.n,0xdd8f04);return (u,n,r,success)=>emits.push({success,balance:memory.get(r.n+0x20)})}};
 context._historical=[];
 vm.createContext(context);vm.runInContext(source,context);
 const nativeLottery={updateBanner:(banner,prices,step)=>{
   nativeUpdates.push({banner,prices,step,emitsBeforeUpdate:emits.length});return {};
 }};
 return {live:context.SAOMDScoutLive.create(new P(0),nativeLottery),api,fixture,events,requests,
   emits,hooks,P,memory,context,nativeUpdates,disposed:()=>disposed};
}
test('backend capability presence controls eligibility instead of the device clock',()=>{
 const s=setup();
 s.context._historical=[{clientId:600000,mode:'normal',options:[{count:1,cost:25}],
   releaseWindow:{startsAt:1,endsAt:2}}];
 s.live.refresh(s.api);
 assert.equal(s.live.canDraw(600000),true);
 const shown=s.live.decorateHistorical([{info:{id:600000}}]);
 assert.equal(shown.length,1);
 assert.equal(shown[0].info.opened_at,0);
 assert.equal(shown[0].info.closed_at,2147483647);
});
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
 const s=setup();
 assert.equal(s.hooks.has(0xba3f5c),false);
 assert.equal(s.live.walletGate(new s.P(0x117bb1c)),false);
 s.live.refresh(s.api);
 assert.equal(s.live.walletGate(new s.P(0x117bb1c)),true);
 assert.equal(s.live.walletGate(new s.P(0xb23908)),false);
});

test('verified historical capability decorates price and sends bound identity',()=>{
 const s=setup();
 s.context._historical=[{clientId:600000,backendBannerId:'hist-20011-v1',sourceTargetId:20011,
   artFile:'20011_scout_top.png',mode:'normal',revision:2,options:[{count:1,cost:17}],poolCount:1}];
 s.live.refresh(s.api);
 assert.equal(s.live.canDraw(600000),true);
 const entry={info:{id:600000,description:'view only'},price_list:[{count_type:1,price:0}]};
 const decorated=s.live.decorateHistorical([entry])[0];
 assert.equal(decorated.price_list[0].price,17);
 s.fixture.backendBannerId='hist-20011-v1';
 s.live.run(s.api,600000,1,2,0,0,0);
 const draw=s.requests.find(r=>r.action==='draw');
 assert.equal(draw.historical.backendBannerId,'hist-20011-v1');
 assert.equal(draw.historical.sourceTargetId,20011);
 assert.equal(draw.historical.cost,17);
});


test('step-up capability decorates current quote and advances after draw',()=>{
 const s=setup();
 s.context._historical=[{clientId:600253,backendBannerId:'personal-stepup-pilot-21181-v2',
   sourceTargetId:21181,artFile:'21181_scout_top_s.png',mode:'step_up',revision:7,poolCount:6,
   stepUp:{available:true,completed:false,sequence:1,step:1,cost:125,count:11,guaranteedCount:0,
     sideOptions:[{count:1,cost:25}]}}];
 s.fixture.backendBannerId='personal-stepup-pilot-21181-v2';
 const one={...s.fixture.native_response.data.items[0]};
 s.fixture.native_response.data.items=Array.from({length:11},()=>({...one}));
 s.fixture.native_response.data.remain_resource=9875;
 s.fixture.nextStepUp={available:true,completed:false,sequence:2,step:2,cost:250,count:11,
   guaranteedCount:0,sideOptions:[{count:1,cost:25}]};
 s.live.refresh(s.api);
 assert.equal(s.live.canDraw(600253),true);
 const entry={info:{id:600253,description:'view only',step:0,step_type:[]},
   price_list:[{count_type:1,price:0}]};
 let decorated=s.live.decorateHistorical([entry])[0];
 assert.equal(decorated.info.step,1);
 assert.equal(decorated.price_list.length,2);
 assert.deepEqual(JSON.parse(JSON.stringify(decorated.price_list.map(x=>[x.count_type,x.price]))),[[1,25],[2,125]]);
 s.live.run(s.api,600253,2,2,1,0,0);
 const draw=s.requests.find(r=>r.action==='draw');
 assert.equal(draw.historical.backendBannerId,'personal-stepup-pilot-21181-v2');
 assert.equal(draw.historical.sequence,1);
 assert.equal(draw.historical.step,1);
 assert.equal(draw.historical.cost,125);
 decorated=s.live.decorateHistorical([entry])[0];
 assert.equal(decorated.info.step,2);
 assert.deepEqual(Array.from(decorated.info.step_type),[1]);
 assert.deepEqual(Array.from(decorated.info.label_image),[]);
 assert.deepEqual(JSON.parse(JSON.stringify(decorated.price_list.map(x=>[x.count_type,x.price]))),[[1,25],[2,250]]);
 assert.deepEqual(JSON.parse(JSON.stringify(s.nativeUpdates[0])),{banner:600253,
   prices:[{count_type:1,price:25},{count_type:2,price:250}],step:2,emitsBeforeUpdate:0});
 assert.equal(s.events.some(e=>e.event==='scout-step-up-next-quote'),true);
});

test('step-up native step mismatch is blocked before backend draw',()=>{
 const s=setup();
 s.context._historical=[{clientId:600253,backendBannerId:'personal-stepup-pilot-21181-v2',
   sourceTargetId:21181,artFile:'21181_scout_top_s.png',mode:'step_up',revision:7,poolCount:6,
   stepUp:{available:true,completed:false,sequence:3,step:3,cost:200,count:11,guaranteedCount:0,
     sideOptions:[{count:1,cost:25}]}}];
 s.live.refresh(s.api);
 s.live.run(s.api,600253,2,2,2,0,0);
 assert.equal(s.requests.some(r=>r.action==='draw'),false);
 assert.equal(s.events.at(-1).event,'scout-step-up-draw-blocked');
 assert.equal(s.events.at(-1).reason,'step-mismatch');
});


test('step-up single is a normal side draw and does not send a sequence',()=>{
 const s=setup();
 s.context._historical=[{clientId:600253,backendBannerId:'personal-stepup-pilot-21181-v2',
   sourceTargetId:21181,artFile:'21181_scout_top_s.png',mode:'step_up',revision:8,poolCount:500,
   stepUp:{available:true,completed:false,sequence:2,step:2,cost:250,count:11,guaranteedCount:0,
     sideOptions:[{count:1,cost:25}]}}];
 s.fixture.backendBannerId='personal-stepup-pilot-21181-v2';
 s.fixture.nextStepUp={available:true,completed:false,sequence:2,step:2,cost:250,count:11,
   guaranteedCount:0,sideOptions:[{count:1,cost:25}]};
 s.live.refresh(s.api);
 s.live.run(s.api,600253,1,2,2,0,0);
 const draw=s.requests.find(r=>r.action==='draw');
 assert.equal(draw.count,1);assert.equal(draw.historical.cost,25);
 assert.equal(draw.historical.sequence,null);assert.equal(draw.historical.step,null);
});

test('result retry price advances from Step 2 250 to Step 3 200 before native result event',()=>{
 const s=setup();
 s.context._historical=[{clientId:600253,backendBannerId:'personal-stepup-pilot-21181-v2',
   sourceTargetId:21181,artFile:'21181_scout_top_s.png',mode:'step_up',revision:8,poolCount:500,
   stepUp:{available:true,completed:false,sequence:2,step:2,cost:250,count:11,guaranteedCount:0,
     sideOptions:[{count:1,cost:25}]}}];
 s.fixture.backendBannerId='personal-stepup-pilot-21181-v2';
 const one={...s.fixture.native_response.data.items[0]};
 s.fixture.native_response.data.items=Array.from({length:11},()=>({...one}));
 s.fixture.nextStepUp={available:true,completed:false,sequence:3,step:3,cost:200,count:11,
   guaranteedCount:0,sideOptions:[{count:1,cost:25}]};
 s.live.refresh(s.api);
 s.live.run(s.api,600253,2,2,2,0,0);
 assert.deepEqual(JSON.parse(JSON.stringify(s.nativeUpdates)),[{banner:600253,
   prices:[{count_type:1,price:25},{count_type:2,price:200}],step:3,emitsBeforeUpdate:0}]);
 assert.equal(s.emits.length,1);
});


test('live catalogue shows every released capability without paging',()=>{
 const s=setup();
 s.context._historical=Array.from({length:25},(_,i)=>({
   clientId:600000+i,backendBannerId:'hist-'+i,sourceTargetId:20000+i,
   artFile:(20000+i)+'_scout_top.png',mode:'normal',revision:1,
   options:[{count:1,cost:25},{count:11,cost:250}],poolCount:1
 }));
 s.live.refresh(s.api);
 const entries=Array.from({length:30},(_,i)=>({
   info:{id:600000+i,description:'x'},price_list:[{count_type:1,price:0}]
 }));
 s.context.SAOMDLiveScoutPage=2;
 const page=s.live.decorateHistorical(entries);
 assert.equal(page.length,25);
 assert.equal(page[0].info.id,600000);
 assert.equal(page.at(-1).info.id,600024);
 const event=s.events.filter(e=>e.event==='scout-live-rotation').at(-1);
 assert.deepEqual(JSON.parse(JSON.stringify(event)),{
   event:'scout-live-rotation',visibleCount:25,paging:false
 });
});
