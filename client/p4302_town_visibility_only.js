/* P4.30.2 SAFE VISIBILITY-ONLY Town recovery.
 *
 * Retires the crashing P4.30.1 runtime hooks, then modifies ONLY the three
 * exact original Town setVisible callsites proved by P4.29:
 *   0xFD389C diamond_shop_base -> visible
 *   0xFD5120 announce_base     -> hidden
 *   0xFD547C mission_base      -> visible
 *
 * No release-gate hook, restriction hook, JNI, backend/catalog access,
 * BannerWidget vector injection, image rerouting, wallet/save/ownership write,
 * Scout draw, or purchase path is installed here.
 */
'use strict';
try{
 if(globalThis.SAOMDP4301TownRestore&&typeof globalThis.SAOMDP4301TownRestore.dispose==='function')
  globalThis.SAOMDP4301TownRestore.dispose();
}catch(_){}
try{
 if(globalThis.SAOMDP429TownProbe&&typeof globalThis.SAOMDP429TownProbe.dispose==='function')
  globalThis.SAOMDP429TownProbe.dispose();
}catch(_){}

globalThis.SAOMDP4302TownVisibility=(()=>{
 const TAG='SAOMD_TOWN_P4302';
 const LIB='libcocos2dcpp.so';
 const SIZE=40330480;
 const SET_VISIBLE=0x17aeab0;
 const CALL=Object.freeze({
  shop:0xfd389c,
  announce:0xfd5120,
  mission:0xfd547c
 });
 const PINS=Object.freeze([
  [0xfd3898,0xd63f0100],
  [0xfd511c,0xd63f0100],
  [0xfd5478,0xd63f0100]
 ]);
 let armed=false,failed=false,timer=null,ticks=0,listener=null;
 function log(event,fields={}){
  const safe={event,build:555,visibilityOnly:true};
  for(const k of ['previous','value','returnRva']){
   const v=fields[k]; if(Number.isSafeInteger(v))safe[k]=v;
  }
  if(typeof fields.reason==='string')safe.reason=fields.reason.slice(0,96);
  try{
   const fn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   fn(4,Memory.allocUtf8String(TAG),
    Memory.allocUtf8String(JSON.stringify(safe)));
  }catch(_){try{console.log(TAG+' '+JSON.stringify(safe));}catch(__){}}
 }
 function rva(mod,address){
  try{
   const d=address.sub(mod.base);
   if(d.compare(ptr(0))<0||d.compare(ptr(mod.size))>=0)return -1;
   return d.toUInt32();
  }catch(_){return -1;}
 }
 function guard(mod){
  if(!mod||mod.name!==LIB||mod.size!==SIZE)
   throw Error('exact build555 module mismatch');
  for(const [off,word] of PINS)
   if(mod.base.add(off).readU32()!==word)
    throw Error('P4.30.2 callsite pin mismatch 0x'+off.toString(16));
 }
 function arm(){
  if(armed||failed)return armed;
  let mod=null;
  try{mod=Process.findModuleByName(LIB);}catch(_){}
  if(!mod)return false;
  try{
   guard(mod);
   listener=Interceptor.attach(mod.base.add(SET_VISIBLE),{
    onEnter(args){
     const ret=rva(mod,this.returnAddress);
     if(ret===CALL.shop){
      const previous=args[1].toInt32()&1;
      args[1]=ptr(1);
      log('town-shop-visible',{previous,value:1,returnRva:ret});
     }else if(ret===CALL.announce){
      const previous=args[1].toInt32()&1;
      args[1]=ptr(0);
      log('town-announce-hidden',{previous,value:0,returnRva:ret});
     }else if(ret===CALL.mission){
      const previous=args[1].toInt32()&1;
      args[1]=ptr(1);
      log('town-mission-visible',{previous,value:1,returnRva:ret});
     }
    }
   });
   armed=true;
   log('town-visibility-only-armed');
   return true;
  }catch(error){
   failed=true;
   log('town-visibility-only-arm-failed',{reason:String(error.message||error)});
   if(listener){try{listener.detach();}catch(_){}listener=null;}
   return false;
  }
 }
 function start(){
  if(armed||failed||timer)return;
  if(arm())return;
  timer=setInterval(()=>{
   ticks++;
   if(arm()||failed||ticks>=480){
    try{clearInterval(timer);}catch(_){}
    timer=null;
    if(!armed&&!failed)log('town-visibility-only-timeout');
   }
  },250);
 }
 function dispose(){
  if(timer){try{clearInterval(timer);}catch(_){}timer=null;}
  if(listener){try{listener.detach();}catch(_){}listener=null;}
  armed=false;
 }
 return Object.freeze({start,arm,dispose,status:()=>Object.freeze({
  armed,failed,visibilityOnly:true,ticks
 })});
})();
try{
 const prior=globalThis.SAOMDP4301TownRestore;
 if(prior&&typeof prior.status==='function'&&prior.status().armed===true)
  throw Error('P4.30.1 still armed after dispose');
 globalThis.SAOMDP4302TownVisibility.start();
}catch(error){
 try{
  const fn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
   'int',['int','pointer','pointer']);
  fn(6,Memory.allocUtf8String('SAOMD_TOWN_P4302'),
   Memory.allocUtf8String(JSON.stringify({
    event:'town-visibility-bootstrap-failed',build:555,
    reason:String(error.message||error).slice(0,96)})));
 }catch(_){}
}
