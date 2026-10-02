/* P4.37 READ-ONLY Town avatar discovery.
 * Exact SAOMD EU build555. Evidence only: no retval/register/memory/backend writes.
 */
'use strict';
globalThis.SAOMDP437TownAvatarProbe=(()=>{
 const TAG='SAOMD_TOWN_P437',LIB='libcocos2dcpp.so',SIZE=40330480;
 const seen=new Set(),listeners=[]; let armed=false,failed=false,timer=null,ticks=0;
 function log(event,fields={}){
  const out={event,build:555,readOnly:true,...fields};
  try{const f=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
   f(4,Memory.allocUtf8String(TAG),Memory.allocUtf8String(JSON.stringify(out)));
  }catch(_){try{console.log(TAG+' '+JSON.stringify(out));}catch(__){}}
 }
 function rva(mod,p){try{const d=p.sub(mod.base);return d.compare(ptr(0))>=0&&d.compare(ptr(mod.size))<0?d.toUInt32():-1;}catch(_){return -1;}}
 function stack(mod,label){
  try{
   const frames=Thread.backtrace(this.context,Backtracer.ACCURATE).slice(0,16).map(p=>rva(mod,p)).filter(x=>x>=0);
   const key=label+':'+frames.join(',');
   if(seen.has(key))return; seen.add(key); log('town-avatar-stack',{label,frames});
  }catch(_){}
 }
 function arm(){
  if(armed||failed)return armed; let mod=null;
  try{mod=Process.findModuleByName(LIB);}catch(_){}
  if(!mod)return false;
  try{
   if(mod.size!==SIZE)throw Error('exact build555 libcocos size mismatch');
   /* cocos2d Node movement/scene graph methods already proved in prior Town work.
    * Observe callers only; never change args or return values. */
   const exports=[
    ['setPosition',0x17af5d0],['addChild',0x17acfd0],['removeFromParent',0x17adf90]
   ];
   for(const [name,off] of exports){
    const at=mod.base.add(off);
    listeners.push(Interceptor.attach(at,{onEnter(args){
     const ret=rva(mod,this.returnAddress);
     if(ret<0)return;
     const k=name+':'+ret;
     if(seen.has(k))return; seen.add(k);
     log('town-node-call',{name,returnRva:ret,node:String(args[0])});
     stack.call(this,mod,name);
    }}));
   }
   armed=true;log('town-avatar-probe-armed',{moduleSize:mod.size});return true;
  }catch(e){failed=true;log('town-avatar-probe-failed',{reason:String(e.message||e)});return false;}
 }
 function start(){if(armed||failed||timer)return;if(arm())return;timer=setInterval(()=>{ticks++;if(arm()||failed||ticks>=480){clearInterval(timer);timer=null;}},250);}
 function dispose(){if(timer)clearInterval(timer);timer=null;for(const l of listeners.splice(0)){try{l.detach();}catch(_){}}}
 return Object.freeze({start,arm,dispose,status:()=>({armed,failed,readOnly:true,ticks,evidence:seen.size})});
})();
try{globalThis.SAOMDP437TownAvatarProbe.start();}catch(_){}
