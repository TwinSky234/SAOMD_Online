const {test}=require('node:test'),assert=require('node:assert/strict'),vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
function setup(available=true, dreamStage=false){
 const events=[],copies=[];let hook,detached=false,next=100;
 class P{constructor(n){this.n=n}add(n){return new P(this.n+n)}sub(p){return new P(this.n-p.n)}toInt32(){return this.n}toUInt32(){return this.n}readPointer(){return this}writeByteArray(){}writeU64(){}writePointer(){}}
 const ctx={Memory:{alloc(){return new P(next++)},allocUtf8String(){return new P(next++)}},send:e=>events.push(e),
 NativeFunction:function(p){if(p.n===0xb0dcfc)return (out,value)=>copies.push(out.n);if(p.n===0x152d564)return ()=>new P(0x9000);if(p.n===0x90e8)return ()=>available;throw Error('Unexpected native call')},
 Interceptor:{attach(p,h){assert.equal(p.n,0xfbc710);hook=h;return {detach(){detached=true}}}}};
 vm.createContext(ctx);vm.runInContext(fs.readFileSync(path.join(__dirname,'../client/historical_banner_preview.js'),'utf8'),ctx);
 if(dreamStage)ctx.SAOMDDreamStageImage='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg';
 const owner=ctx.SAOMDHistoricalBannerImages.install(new P(0));
 function invoke(id,caller){const frame={returnAddress:new P(caller),context:{x8:new P(99)}};hook.onEnter.call(frame,[new P(id)]);hook.onLeave.call(frame)}
 return {ctx,events,copies,invoke,owner,detached:()=>detached};
}
test('only the three pilot IDs at verified Scout callers change the native string',()=>{
 const s=setup();for(const id of [556001,556091,556109])s.invoke(id,0x115d994);
 s.invoke(556001,0x115e0c0);s.invoke(555001,0x115d994);s.invoke(556001,0x1234);
 assert.deepEqual(s.copies,[99,99,99,99]);s.owner.dispose();assert.equal(s.detached(),true);
 for(const b of s.ctx.SAOMDHistoricalBanners)assert.equal(b.info.button_image_path,'');
});
test('permanent Dream Stage artwork routes for the Personal Scout identity',()=>{
 const s=setup(true,true);s.invoke(555001,0x115d994);s.invoke(555001,0x115e0c0);
 assert.deepEqual(s.copies,[99,99]);
 assert.equal(s.events.filter(e=>e.event==='scout-preview-banner-image-routed').length,2);
});
test('inaccessible image is reported without replacing the native string',()=>{
 const s=setup(false);s.invoke(556001,0x115d994);assert.equal(s.copies.length,0);
 assert.equal(s.events[0].available,false);assert.equal(s.events[1].event,'scout-preview-banner-image-failed');
});
