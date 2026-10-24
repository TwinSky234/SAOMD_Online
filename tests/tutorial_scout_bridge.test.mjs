import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../client/experimental/tutorial_scout.js',import.meta.url),'utf8');
function fixture(fresh,root=null){
 let callbacks=0,functions=0,response,deliveries=0;const requests=[],logs=[];
 const bindings={sl_tutorial_mode:()=>fresh?0:1,sl_request_tutorial:op=>{requests.push(op);return 1;},sl_tutorial_resource_root:()=>root||({isNull:()=>true}),sl_configure_tutorial_response:fn=>{response=fn;return 1;},__android_log_write:(_level,_tag,event)=>logs.push(event)};
 const context={Process:{getModuleByName:()=>({base:{add:x=>x},getExportByName:s=>s})},Module:{getGlobalExportByName:s=>s},
  NativeFunction:function(name){functions++;if(name===0xdd8f04)return ()=>{deliveries++;};if(!bindings[name])throw Error('Unexpected native function');return bindings[name];},
  NativeCallback:function(fn){callbacks++;return fn;},Memory:{allocUtf8String:s=>s},ptr:x=>x};
 vm.runInNewContext(source,context);return {context,requests,logs,get deliveries(){return deliveries;},get callbacks(){return callbacks;},get functions(){return functions;},get response(){return response;}};
}
test('callback/trampolines are allocated at boot, not inside the translated Scout callback',()=>{
 const f=fixture(true),functions=f.functions;assert.equal(f.callbacks,1);
 assert.equal(f.context.SAOMDTutorialScout.list({}, {}, null),true);
 assert.deepEqual(f.requests,[1]);assert.equal(f.callbacks,1);assert.equal(f.functions,functions);
 f.response(1,{readUtf8String:()=>'{"error":"unavailable"}'});
 assert.ok(f.logs.includes('tutorial-scout-response-or-native-delivery-pending'));
});
test('existing profiles do not schedule tutorial network requests',()=>{
 const f=fixture(false);assert.equal(f.context.SAOMDTutorialScout.list({}, {}, null),false);
 assert.equal(f.context.SAOMDTutorialScout.draw({},4005,1,4,0,0),false);assert.deepEqual(f.requests,[]);
});

test('party reader revalidates only the fresh authenticated delivery API and never selects a formation',()=>{
 const f=fixture(true,{isNull:()=>false,readUtf8String:()=>'/data/user/10/com.bandainamcoent.saomdeu/files/download'});
 const api={isNull:()=>false,equals:p=>p===api,add:()=>({readU64:()=>({toString:()=> '1'})})};
 const otherApi={isNull:()=>false,equals:p=>p===otherApi};let repairs=0;
 f.context.SAOMDR5OwnedNativeHydrator={prepareScoutResultOwner:(p,plan)=>{assert.equal(p,api);assert.equal(plan.expectedNativeCount,2);repairs++;return true;}};
 assert.equal(f.context.SAOMDTutorialScout.ensureOwners(api),false);
 f.context.SAOMDTutorialScout.list(api,{deliverList(){}},null);
 const base={version:1,build:555,scope:'reconstructed-free-tutorial-scout',cost:0,revision:'approximate-seven-v1',player_id:'isolated-test'};
 f.response(1,{readUtf8String:()=>JSON.stringify({...base,eligible:true,banner:{info:{id:4005,type:4}}})});
 f.context.SAOMDTutorialScout.draw(api,4005,1,4,0,0);
 f.response(2,{readUtf8String:()=>JSON.stringify({...base,claim_id:'test-claim',master_id:25002,owned_profile:{player:{id:'isolated-test'},inventory:[{character_id:11001,backend_owned_id:20,level:1},{character_id:25002,backend_owned_id:21,level:1,rarity:5}]}})});
 // Native result rendering is outside this fixture. The verified owner plan
 // is retained independently for the original subsequent party read.
 assert.equal(repairs,1);assert.equal(f.context.SAOMDTutorialScout.ensureOwners(otherApi),false);
 assert.equal(f.context.SAOMDTutorialScout.ensureOwners(api),true);assert.equal(repairs,2);
 assert.ok(f.logs.includes('tutorial-party-native-owners-revalidated'));
});

test('same saved claim acknowledges a newly entered guide, while duplicate delivery to the same guide is suppressed',()=>{
 const f=fixture(true,{isNull:()=>false,readUtf8String:()=>'/isolated/download'});
 const api={isNull:()=>false,equals:p=>p===api};
 const pointer={add(){return this;},writeByteArray(){},writeU64(){},writePointer(){},writeS32(){},writeU32(){},readPointer(){return this;}};
 f.context.Memory.alloc=()=>pointer;
 f.context.SAOMDNativeCodec={create:()=>({})};
 f.context.SAOMDNativeScoutResult={create:()=>({parse:()=>({vector:pointer})})};
 let ownershipChecks=0;f.context.SAOMDR5OwnedNativeHydrator={prepareScoutResultOwner:()=>{ownershipChecks++;return true;}};
 const base={version:1,build:555,scope:'reconstructed-free-tutorial-scout',cost:0,revision:'approximate-seven-v1',player_id:'isolated-test'};
 const catalogue=()=>{
  f.context.SAOMDTutorialScout.list(api,{deliverList(){}},null);
  f.response(1,{readUtf8String:()=>JSON.stringify({...base,eligible:true,banner:{info:{id:4005,type:4}}})});
 };
 const receipt=()=>{
  f.context.SAOMDTutorialScout.draw(api,4005,1,4,0,0);
  f.response(2,{readUtf8String:()=>JSON.stringify({...base,claim_id:'unchanged-saved-claim',master_id:25002,owned_profile:{player:{id:'isolated-test'},inventory:[{character_id:11001,backend_owned_id:20,level:1},{character_id:25002,backend_owned_id:21,level:1,rarity:5}]}})});
 };
 catalogue();receipt();assert.equal(f.deliveries,1);assert.equal(ownershipChecks,1);
 receipt();assert.equal(f.deliveries,1);assert.equal(ownershipChecks,1);
 catalogue();receipt();assert.equal(f.deliveries,2);assert.equal(ownershipChecks,2);
});

test('private banner path exception is limited to the eligible tutorial and exact PNG',()=>{
 const imageSource=fs.readFileSync(new URL('../client/historical_banner_preview.js',import.meta.url),'utf8');
 const begin=imageSource.indexOf('setDynamic(clientId,path){')+'setDynamic'.length;
 const end=imageSource.indexOf('},',begin)+1;
 const routes=new Map(),ctx={paths:routes,SAOMDTutorialScoutEnabled:false};
 const route=vm.runInNewContext('(function'+imageSource.slice(begin,end)+')',ctx);
 const path='/data/user/10/com.bandainamcoent.saomdeu/files/download/images/lottery/image_lottery_tutorial_4005_s.png';
 assert.throws(()=>route(4005,path));ctx.SAOMDTutorialScoutEnabled=true;route(4005,path);assert.equal(routes.get(4005),path);
 assert.throws(()=>route(555001,path));assert.throws(()=>route(4005,path.replace('/10/','/10/../')));
 assert.throws(()=>route(4005,path.replace('4005','4006')));
 route(555001,'/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview/existing.png');
});
