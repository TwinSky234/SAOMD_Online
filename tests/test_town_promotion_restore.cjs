const {test}=require('node:test');
const assert=require('node:assert/strict');
const {selectTownPromotions,readTownPromotionCache,installTownPromotionRestore}=require('../client/town_promotion_restore.js');
const promo={masterBannerId:15,sourceTargetId:20033,manifestRevision:6,actionKind:'scout',cachePath:'banner-preview/20033_scout_banner.png'};
const envelope=banners=>({scope:'r5-in-game-scout-preview',catalog:{scope:'registered-live-scout-catalog',build:555,banners}});
test('only bounded authenticated native-build catalog accepted',()=>{
 for(const e of [null,{},envelope(Array(65).fill({})),{...envelope([]),scope:'other'}])assert.throws(()=>selectTownPromotions(e));
 assert.deepEqual(selectTownPromotions(envelope([{townPromo:promo}])),[{id:15,source:20033,revision:6,path:'/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview/20033_scout_banner.png'}]);
});
test('reject unsafe paths, native IDs and unsupported actions; deduplicate and cap',()=>{
 for(const patch of [{masterBannerId:0},{masterBannerId:2147483648},{sourceTargetId:0},{manifestRevision:0},{actionKind:'purchase'},{cachePath:'banner-preview/../save.png'},{cachePath:'banner-preview/a..png'},{cachePath:'/sdcard/banner.png'}])assert.equal(selectTownPromotions(envelope([{townPromo:{...promo,...patch}}])).length,0);
 assert.equal(selectTownPromotions(envelope([{townPromo:promo},{townPromo:promo}])).length,1);
 assert.equal(selectTownPromotions(envelope(Array.from({length:30},(_,i)=>({townPromo:{...promo,masterBannerId:i+1}})))).length,16);
});
test('native guards fail before installing hooks',()=>{
 let hooks=0;
 assert.throws(()=>installTownPromotionRestore({name:'other',size:40330504},{Interceptor:{attach:()=>hooks++}}));
 assert.throws(()=>installTownPromotionRestore({name:'libcocos2dcpp.so',size:40330504,base:{add:()=>({readU32:()=>0})}},{Interceptor:{attach:()=>hooks++}}));
 assert.equal(hooks,0);
});

function nativeFixture(){
 const cells=new Map(),hooks=new Map(),calls=[];let next=0x80000000;
 const pins=new Map([[0xfd4d74,0x6db923e9],[0xc319b0,0xa9be4ff4],[0xba2194,0xa9bd57f6],[0x152d564,0xa9be4ff4],[0x17dfc90,0xa9bc5ff8]]);
 class Pointer{
  constructor(n){this.n=n;}add(n){return new Pointer(this.n+n);}isNull(){return !this.n;}equals(p){return this.n===p.n;}
  toInt32(){return this.n|0;}toUInt32(){return this.n>>>0;}readU32(){return pins.get(this.n-0x10000000)||cells.get(this.n)||0;}
  writeU32(v){cells.set(this.n,v);}writeU64(v){cells.set(this.n,v);}writePointer(v){cells.set(this.n,v);}
  readPointer(){return cells.get(this.n)||new Pointer(0);}writeByteArray(){}
 }
 const alloc=()=>new Pointer(next+=256),base=new Pointer(0x10000000),files=alloc(),table=alloc(),check=alloc();
 files.writePointer(table);table.add(0xe8).writePointer(check);
 const env={Memory:{alloc,allocUtf8String:alloc},ptr:n=>new Pointer(n),
  NativeFunction:function(p){return (...args)=>{const r=p.n-base.n;calls.push([r,args]);
   if(r===0xba2194)return files;if(r===0x152d564)return files;
   if(r===0xc319b0)return new Pointer(args[1]===15?0x60000000:0);
   if(r===0x17dfc90){assert.equal(args[2],1);assert.equal(typeof args[2],'number');return;}
   if(p.n===check.n)return 1;throw Error('Unexpected native call');};},
  Interceptor:{attach(p,cb){hooks.set(p.n-base.n,cb);return {detach(){}};}}};
 installTownPromotionRestore({name:'libcocos2dcpp.so',size:40330504,base},env,()=>{},()=>envelope([{townPromo:promo}]));
 return {cells,hooks,calls,Pointer,alloc};
}
test('original Town-only initialization receives verified master IDs and one bounded search path',()=>{
 const f=nativeFixture(),hook=f.hooks.get(0xfd4d74),v=f.alloc(),original=f.alloc();
 v.writePointer(original);v.add(8).writePointer(original);
 for(const position of [0,2,3]){const args=[f.alloc(),v,new f.Pointer(position)];hook.onEnter.call({},args);assert.equal(args[1],v);}
 assert.equal(f.calls.length,0);assert.equal(f.hooks.size,1);
 const scope={threadId:4},args=[f.alloc(),v,new f.Pointer(1)];hook.onEnter.call(scope,args);
 assert.notEqual(args[1],v);const first=args[1].readPointer().readPointer();assert.equal(first.readU32(),15);
 assert.equal(f.calls.filter(c=>c[0]===0x17dfc90).length,1);hook.onLeave.call(scope);
 assert.equal(v.readPointer(),original); // caller's original vector is not rewritten
 const nonempty=f.alloc();nonempty.writePointer(original);nonempty.add(8).writePointer(original.add(8));
 const other=[f.alloc(),nonempty,new f.Pointer(1)],s={threadId:4};hook.onEnter.call(s,other);hook.onLeave.call(s);assert.equal(other[1],nonempty);
});

test('file handoff accepts only current-process fresh bounded metadata and always closes',()=>{
 const now=Date.now();let closed=0,raw='';const value={...envelope([]),preparedForProcess:123,preparedAt:now,validUntil:now+300000};
 const env={Process:{id:123},NativeFunction:()=>assert.fail('No Java/native reentry permitted'),
  File:function(path,mode){assert.equal(mode,'r');assert.equal(path,'/sdcard/Android/data/com.bandainamcoent.saomdeu/files/town-promotions/catalog.json');
   return {readText(size){assert.equal(size,524289);return raw;},close(){closed++;}};}};
 raw=JSON.stringify(value);assert.deepEqual(readTownPromotionCache(env),value);
 for(const patch of [{preparedForProcess:124},{preparedAt:now+300000},{validUntil:now-1},{validUntil:now+900000}]){
  raw=JSON.stringify({...value,...patch});assert.equal(readTownPromotionCache(env),null);
 }
 raw='x'.repeat(524289);assert.equal(readTownPromotionCache(env),null);
 raw='{bad';assert.equal(readTownPromotionCache(env),null);assert.equal(closed,7);
});
test('promotion-only adapter never adds another shared Shop/Scout handler or offline getter hook',()=>{
 const fs=require('node:fs');
 const source=fs.readFileSync(require.resolve('../client/town_promotion_restore.js'),'utf8');
 assert.equal(source.includes('0xb238dc'),false);
 assert.equal(source.includes('0xba3f5c'),false);
 assert.equal(source.includes('restoreDiamondShop'),false);
 const builder=fs.readFileSync(require.resolve('../tools/build_town_promotion_candidate.py'),'utf8');
 assert.equal(builder.includes('restoreDiamondShop'),false);
});
