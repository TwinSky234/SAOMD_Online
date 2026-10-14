/* P4.48.61 READ-ONLY Menu + Town Shop mapping probe.
 *
 * Purpose:
 * - enumerate original MenuPopupUI release-gate calls while MENU is opened;
 * - observe original MenuPopupUI node lookups and returned node pointers;
 * - observe visibility/touch-state writes for only those captured menu nodes;
 * - retain known Shop/Mission evidence without modifying any result or state.
 *
 * This probe NEVER changes retval/registers/arguments/game memory, backend,
 * save, wallet, ownership, Scout, MULTI, quest/story state, or room state.
 */
'use strict';

globalThis.SAOMDP44861MenuShopProbe=(()=>{
 const TAG='SAOMD_MENU_P44861';
 const LIB='libcocos2dcpp.so';
 const SIZE=40330480;
 const RVA=Object.freeze({
  releaseGate:0xdeffb4,
  nodeLookup:0xfb0a40,
  setVisible:0x17aeab0,
  touchState:0x16af368
 });
 const MENU_MIN=0x1239000;
 const MENU_MAX=0x123c500;
 const TOWN_NODE_RETURNS=Object.freeze({
  0xfd36a8:'announce_base',
  0xfd3724:'mission_base',
  0xfd383c:'diamond_shop_base',
  0xfd3960:'banner_base_quest_selection',
  0xfd39b0:'banner_base_town'
 });
 const KNOWN=Object.freeze({
  0x12397e0:'exchange-shop-feature15',
  0x1239858:'mission-feature1-visible',
  0x1239944:'mission-feature1-followup'
 });
 const PINS=Object.freeze([
  [0xdeffb4,0xa9be4ff4],[0xdeffb8,0xa9017bfd],
  [0xfb0a40,0xa9bd57f6],[0xfb0a44,0xa9014ff4],
  [0x12397d4,0x97ee528f],[0x12397d8,0x32000fe1],
  [0x12397dc,0x97eed9f6],[0x12397e0,0x12000001],
  [0x123984c,0x97ee5271],[0x1239850,0x320003e1],
  [0x1239854,0x97eed9d8],[0x1239858,0x320003f5],
  [0x1239938,0x97ee5236],[0x123993c,0x320003e1],
  [0x1239940,0x97eed99d],[0x1239944,0x360002e0]
 ]);
 let armed=false,failed=false,timer=null,ticks=0,seq=0;
 const listeners=[];
 const nodes=new Map();
 const gateCounts=new Map();
 const nodeCounts=new Map();
 const MAX=900;
 function log(event,fields={}){
  if(seq>=MAX)return;
  seq++;
  const p={event,seq,build:555,readOnly:true,...fields};
  try{
   const f=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
   f(4,Memory.allocUtf8String(TAG),Memory.allocUtf8String(JSON.stringify(p)));
  }catch(_){try{console.log(TAG+' '+JSON.stringify(p));}catch(__){}}
 }
 function rva(mod,address){
  try{
   const d=address.sub(mod.base);
   if(d.compare(ptr(0))<0||d.compare(ptr(mod.size))>=0)return -1;
   return d.toUInt32();
  }catch(_){return -1;}
 }
 function inMenu(x){return x>=MENU_MIN&&x<MENU_MAX;}
 function safeCString(p){
  try{
   if(!p||p.isNull())return null;
   const s=p.readUtf8String(96);
   if(!s||s.length<1||s.length>80)return null;
   if(!/^[A-Za-z0-9_\-\.\/ ]+$/.test(s))return null;
   return s;
  }catch(_){return null;}
 }
 function guard(mod){
  if(!mod||mod.name!==LIB||mod.size!==SIZE)throw Error('exact build555 libcocos module size mismatch');
  for(const [off,word] of PINS){
   const got=mod.base.add(off).readU32();
   if(got!==word)throw Error('native pin mismatch at 0x'+off.toString(16)+' got=0x'+got.toString(16));
  }
 }
 function nodeLabel(ptrValue){
  const x=nodes.get(String(ptrValue));
  return x||null;
 }
 function arm(){
  if(armed||failed)return armed;
  let mod=null;try{mod=Process.findModuleByName(LIB);}catch(_){}
  if(!mod)return false;
  try{
   guard(mod);

   listeners.push(Interceptor.attach(mod.base.add(RVA.releaseGate),{
    onEnter(args){
     const ret=rva(mod,this.returnAddress);
     if(!inMenu(ret)){this.watch=false;return;}
     this.watch=true; this.ret=ret;
     let featureId=null;try{featureId=args[1].toInt32();}catch(_){}
     this.featureId=featureId;
     const key=ret+':'+featureId;
     const n=(gateCounts.get(key)||0)+1;gateCounts.set(key,n);
     if(n<=8)log('menu-release-gate-enter',{
      featureId,returnRva:ret,known:KNOWN[ret]||null,hit:n
     });
    },
    onLeave(result){
     if(!this.watch)return;
     let raw=null;try{raw=result.toInt32();}catch(_){}
     const key=this.ret+':'+this.featureId+':leave';
     const n=(gateCounts.get(key)||0)+1;gateCounts.set(key,n);
     if(n<=8)log('menu-release-gate-result',{
      featureId:this.featureId,returnRva:this.ret,known:KNOWN[this.ret]||null,
      raw,result:(raw===null?null:(raw&1)),hit:n
     });
    }
   }));

   listeners.push(Interceptor.attach(mod.base.add(RVA.nodeLookup),{
    onEnter(args){
     const ret=rva(mod,this.returnAddress);
     const townName=TOWN_NODE_RETURNS[ret]||null;
     if(!inMenu(ret)&&!townName){this.watch=false;return;}
     this.watch=true;this.ret=ret;this.townName=townName;
     this.arg1=safeCString(args[1]);
     this.arg2=safeCString(args[2]);
    },
    onLeave(result){
     if(!this.watch||!result||result.isNull())return;
     const name=this.townName||this.arg1||this.arg2||null;
     const label={lookupReturnRva:this.ret,name};
     nodes.set(String(result),label);
     const key=String(this.ret)+':'+String(name);
     const n=(nodeCounts.get(key)||0)+1;nodeCounts.set(key,n);
     if(n<=5)log('menu-node-resolved',{
      lookupReturnRva:this.ret,name,node:String(result),hit:n
     });
    }
   }));

   listeners.push(Interceptor.attach(mod.base.add(RVA.setVisible),{
    onEnter(args){
     const info=nodeLabel(args[0]);if(!info)return;
     let value=null;try{value=args[1].toInt32()&1;}catch(_){}
     log('menu-node-visibility',{
      lookupReturnRva:info.lookupReturnRva,name:info.name,node:String(args[0]),
      value,callerRva:rva(mod,this.returnAddress)
     });
    }
   }));

   listeners.push(Interceptor.attach(mod.base.add(RVA.touchState),{
    onEnter(args){
     const info=nodeLabel(args[0]);if(!info)return;
     let value=null;try{value=args[1].toInt32()&1;}catch(_){}
     log('menu-node-touch-state',{
      lookupReturnRva:info.lookupReturnRva,name:info.name,node:String(args[0]),
      value,callerRva:rva(mod,this.returnAddress)
     });
    }
   }));

   armed=true;
   log('menu-shop-probe-ready',{
    menuMin:MENU_MIN,menuMax:MENU_MAX,
    knownShopGateReturn:0x12397e0,knownShopFeatureId:15,
    knownMissionGateReturn:0x1239858,knownMissionFeatureId:1,
    modifiesGameLogic:false
   });
   return true;
  }catch(e){
   failed=true;
   log('menu-shop-probe-arm-failed',{reason:String(e.message||e).slice(0,180)});
   for(const h of listeners.splice(0)){try{h.detach();}catch(_){} }
   return false;
  }
 }
 function start(){
  if(armed||failed||timer)return;
  if(arm())return;
  timer=setInterval(()=>{
   ticks++;
   if(arm()||failed||ticks>=480){
    try{clearInterval(timer);}catch(_){} timer=null;
    if(!armed&&!failed)log('menu-shop-probe-module-timeout');
   }
  },250);
 }
 function dispose(){
  if(timer){try{clearInterval(timer);}catch(_){}timer=null;}
  for(const h of listeners.splice(0)){try{h.detach();}catch(_){} }
  nodes.clear();gateCounts.clear();nodeCounts.clear();armed=false;
 }
 return Object.freeze({start,arm,dispose,status:()=>Object.freeze({
  armed,failed,readOnly:true,ticks,events:seq,trackedNodes:nodes.size
 })});
})();
try{globalThis.SAOMDP44861MenuShopProbe.start();}catch(_){}
