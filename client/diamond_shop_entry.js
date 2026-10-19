/* Restore the original type-0 diamond popup route without installing another
 * listener on the shared Scout handler or its already-instrumented getter. */
'use strict';
const DIAMOND_ENTRY_RVA=0xb23908;
const DIAMOND_ENTRY_BEFORE=[0x12000008,0x370003e8,0xf9401288,0xb40003a8,0xb9402508];
const DIAMOND_ENTRY_AFTER=[0xf9401288,0xb40003e8,0xb9402508,0x34000048,0x37000380];
function verifyOriginalDiamondShopEntry(game,env=globalThis,report=()=>{}){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504)throw Error('Unverified diamond Shop image');
 const start=game.base.add(DIAMOND_ENTRY_RVA);
 for(let i=0;i<5;i++)if(start.add(i*4).readU32()!==DIAMOND_ENTRY_AFTER[i])throw Error('Diamond Shop route prefix mismatch');
 // Keep the party restriction and existing caller return address unchanged.
 if(game.base.add(0xb238fc).readU32()!==0x37000468||game.base.add(0xb2391c).readU32()!==0x7100091f)
  throw Error('Diamond Shop surrounding route mismatch');
 report('diamond-shop-original-route-ready',{packagedCorrection:true,scoutHandlerHooksAdded:0,paymentCallbacksChanged:false});
}
if(typeof module!=='undefined')module.exports={verifyOriginalDiamondShopEntry,DIAMOND_ENTRY_RVA,DIAMOND_ENTRY_BEFORE,DIAMOND_ENTRY_AFTER};
else globalThis.verifyOriginalDiamondShopEntry=verifyOriginalDiamondShopEntry;
