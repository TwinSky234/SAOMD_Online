const {test}=require('node:test'),assert=require('node:assert/strict');
const {verifyOriginalDiamondShopEntry,DIAMOND_ENTRY_RVA,DIAMOND_ENTRY_AFTER}=require('../client/diamond_shop_entry.js');
test('packaged diamond route is verified without adding hooks or rewriting running code',()=>{
 const cells=new Map(DIAMOND_ENTRY_AFTER.map((v,i)=>[DIAMOND_ENTRY_RVA+i*4,v]));cells.set(0xb238fc,0x37000468);cells.set(0xb2391c,0x7100091f);
 class P{constructor(n){this.n=n;}add(n){return new P(this.n+n);}readU32(){return cells.get(this.n);}}
 const env={Interceptor:{attach(){assert.fail('No hook additions');}},Memory:{patchCode(){assert.fail('No runtime code mutation');}}};
 const game={name:'libcocos2dcpp.so',size:40330504,base:new P(0)};let ready=false;
 verifyOriginalDiamondShopEntry(game,env,()=>ready=true);assert.equal(ready,true);
 cells.set(DIAMOND_ENTRY_RVA,0);assert.throws(()=>verifyOriginalDiamondShopEntry(game,env));
 assert.throws(()=>verifyOriginalDiamondShopEntry({...game,size:0},env));
});
