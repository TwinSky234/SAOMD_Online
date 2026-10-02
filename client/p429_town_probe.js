/* P4.29 READ-ONLY Town feature-gate / BannerWidget probe.
 *
 * Exact target: SAOMD EU build555 libcocos2dcpp from the user-supplied,
 * currently installed P4.20 ARM64 split. This probe observes ONLY the exact
 * original MenuPopupUI Mission/Exchange-Shop release checks and BannerWidget
 * init. It never changes retval/registers/game memory, backend, wallet or save.
 */
'use strict';
globalThis.SAOMDP429TownProbe=(()=>{
 const TAG='SAOMD_TOWN_P429';
 const LIB='libcocos2dcpp.so';
 const SIZE=40330480;
 const RVAS=Object.freeze({
  gate:0xdeffb4,
  shopReturn:0x12397e0,
  missionVisibilityReturn:0x1239858,
  missionFollowupReturn:0x1239944,
  bannerWidgetInit:0xfd355c,
  nodeLookup:0xfb0a40
 });
 const NODE_RETURNS=Object.freeze(new Map([
  [0xfd36a8,'announce-base'],
  [0xfd3724,'mission-base'],
  [0xfd383c,'diamond-shop-base'],
  [0xfd3960,'banner-base-quest-selection'],
  [0xfd39b0,'banner-base-town']
 ]));
 const PINS=Object.freeze([
  [0xdeffb4,0xa9be4ff4],[0xdeffb8,0xa9017bfd],
  [0x12397d4,0x97ee528f],[0x12397d8,0x32000fe1],
  [0x12397dc,0x97eed9f6],[0x12397e0,0x12000001],
  [0x123984c,0x97ee5271],[0x1239850,0x320003e1],
  [0x1239854,0x97eed9d8],[0x1239858,0x2a0003f5],
  [0x1239938,0x97ee5236],[0x123993c,0x320003e1],
  [0x1239940,0x97eed99d],[0x1239944,0x360002e0],
  [0xfd355c,0x6db82beb],[0xfd3560,0x6d0123e9],
  [0xfd3598,0x941f6a8e],[0xfd359c,0x36002780],
  [0xfd3a8c,0x2a1f03e0],[0xfd4230,0x320003e0],
  [0xfb0a40,0xa9bd57f6],[0xfb0a44,0xa9014ff4]
 ]);
 let armed=false,failed=false,timer=null,ticks=0;
 const listeners=[];
 const counts=new Map();
 const townNodes=new Map();
 const visibilityHooks=new Map();
 function log(event,fields={}){
  const safe={event,build:555,readOnly:true};
  for(const k of ['featureId','result','returnRva','hit']){
   const v=fields[k];
   if(Number.isSafeInteger(v))safe[k]=v;
  }
  const line=JSON.stringify(safe);
  try{
   const fn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   fn(4,Memory.allocUtf8String(TAG),Memory.allocUtf8String(line));
  }catch(_){try{console.log(TAG+' '+line);}catch(__){}}
 }
 function limited(key,event,fields={}){
  const n=(counts.get(key)||0)+1;counts.set(key,n);
  if(n<=12)log(event,{...fields,hit:n});
 }
 function rvaOf(mod,address){
  try{
   const delta=address.sub(mod.base);
   if(delta.compare(ptr(0))<0||delta.compare(ptr(mod.size))>=0)return -1;
   return delta.toUInt32();
  }catch(_){return -1;}
 }
 function guard(mod){
  if(!mod||mod.name!==LIB||mod.size!==SIZE)
   throw Error('exact build555 libcocos module size mismatch');
  for(const [rva,word] of PINS)
   if(mod.base.add(rva).readU32()!==word)
    throw Error('exact P4.29 native code pin mismatch at 0x'+rva.toString(16));
 }
 function armVisibilityFor(mod,node,key){
  try{
   if(!node||node.isNull())return;
   townNodes.set(node.toString(),key);
   const vtable=node.readPointer();
   if(vtable.isNull())return;
   const method=vtable.add(0x160).readPointer();
   if(method.isNull())return;
   const methodRva=rvaOf(mod,method);
   if(methodRva<0)return;
   limited('resolve-'+key,'town-'+key+'-node-resolved',{returnRva:methodRva});
   const hookKey=method.toString();
   if(visibilityHooks.has(hookKey))return;
   const listener=Interceptor.attach(method,{
    onEnter(args){
     const nodeKey=townNodes.get(args[0].toString());
     if(!nodeKey)return;
     const visible=args[1].toInt32()&1;
     limited('visible-'+nodeKey,'town-'+nodeKey+'-visibility',
      {result:visible,returnRva:rvaOf(mod,this.returnAddress)});
    }
   });
   visibilityHooks.set(hookKey,listener);
   listeners.push(listener);
  }catch(_){
   limited('visibility-hook-failed-'+key,'town-'+key+'-visibility-hook-failed');
  }
 }
 function arm(){
  if(armed||failed)return armed;
  let mod=null;
  try{mod=Process.findModuleByName(LIB);}catch(_){}
  if(!mod)return false;
  try{
   guard(mod);
   const gate=Interceptor.attach(mod.base.add(RVAS.gate),{
    onEnter(args){
     const featureId=args[1].toInt32();
     const returnRva=rvaOf(mod,this.returnAddress);
     let key=null,event=null;
     if(featureId===15&&returnRva===RVAS.shopReturn){
      key='shop';event='town-shop-visibility-check';
     }else if(featureId===1&&returnRva===RVAS.missionVisibilityReturn){
      key='mission-visible';event='town-mission-visibility-check';
     }else if(featureId===1&&returnRva===RVAS.missionFollowupReturn){
      key='mission-followup';event='town-mission-followup-check';
     }
     this.p429=key?{key,event,featureId,returnRva}:null;
     if(this.p429)
      limited(key+'-enter',event+'-enter',{featureId,returnRva});
    },
    onLeave(retval){
     const s=this.p429;
     if(!s)return;
     const result=retval.toInt32()&1;
     limited(s.key+'-leave',s.event+'-result',
      {featureId:s.featureId,returnRva:s.returnRva,result});
    }
   });
   listeners.push(gate);
   const lookup=Interceptor.attach(mod.base.add(RVAS.nodeLookup),{
    onEnter(){
     const returnRva=rvaOf(mod,this.returnAddress);
     this.p429NodeKey=NODE_RETURNS.get(returnRva)||null;
    },
    onLeave(retval){
     if(!this.p429NodeKey||retval.isNull())return;
     armVisibilityFor(mod,retval,this.p429NodeKey);
    }
   });
   listeners.push(lookup);
   const banner=Interceptor.attach(mod.base.add(RVAS.bannerWidgetInit),{
    onEnter(){
     const returnRva=rvaOf(mod,this.returnAddress);
     this.p429ReturnRva=returnRva;
     limited('banner-enter','town-banner-widget-init-enter',{returnRva});
    },
    onLeave(retval){
     const result=retval.toInt32()&1;
     limited('banner-leave','town-banner-widget-init-result',
      {returnRva:this.p429ReturnRva,result});
    }
   });
   listeners.push(banner);
   armed=true;
   log('town-probe-armed');
   return true;
  }catch(_){
   failed=true;
   log('town-probe-pin-or-attach-failed');
   for(const listener of listeners.splice(0)){
    try{listener.detach();}catch(__){}
   }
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
    if(!armed&&!failed)log('town-probe-module-timeout');
   }
  },250);
 }
 function dispose(){
  if(timer){try{clearInterval(timer);}catch(_){}timer=null;}
  for(const listener of listeners.splice(0)){
   try{listener.detach();}catch(_){}
  }
  visibilityHooks.clear();townNodes.clear();
  armed=false;
 }
 return Object.freeze({start,arm,dispose,status:()=>Object.freeze({
  armed,failed,readOnly:true,ticks,listeners:listeners.length,
  townNodes:townNodes.size,visibilityMethods:visibilityHooks.size
 })});
})();
try{globalThis.SAOMDP429TownProbe.start();}catch(_){}
