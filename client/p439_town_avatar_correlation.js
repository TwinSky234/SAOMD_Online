/* P4.39 READ-ONLY Town avatar correlation probe. Exact SAOMD EU build555. */
'use strict';
globalThis.SAOMDP439TownAvatarCorrelation=(()=>{
 const TAG='SAOMD_TOWN_P439',LIB='libcocos2dcpp.so',SIZE=40330480;
 const OFFSETS=[20960340,20960940,20972328];
 const listeners=[], counts=new Map(); let armed=false,failed=false,timer=null,ticks=0,seq=0;
 function log(event,fields={}){const o={event,build:555,readOnly:true,...fields};try{const f=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);f(4,Memory.allocUtf8String(TAG),Memory.allocUtf8String(JSON.stringify(o)));}catch(_){try{console.log(TAG+' '+JSON.stringify(o));}catch(__){}}}
 function rva(m,p){try{const d=p.sub(m.base);return d.compare(ptr(0))>=0&&d.compare(ptr(m.size))<0?d.toUInt32():-1;}catch(_){return -1;}}
 function bump(p){const k=String(p),n=(counts.get(k)||0)+1;counts.set(k,n);return n;}
 function arm(){if(armed||failed)return armed;let m=null;try{m=Process.findModuleByName(LIB);}catch(_){}if(!m)return false;try{
  if(m.size!==SIZE)throw Error('exact build555 libcocos size mismatch');
  for(const off of OFFSETS){listeners.push(Interceptor.attach(m.base.add(off),{onEnter(args){
   seq++;const a0=String(args[0]),a1=String(args[1]),a2=String(args[2]);const c0=bump(args[0]),c1=bump(args[1]);
   let frames=[];try{frames=Thread.backtrace(this.context,Backtracer.ACCURATE).slice(0,14).map(p=>rva(m,p)).filter(x=>x>=0);}catch(_){}
   log('town-avatar-correlation',{seq,hookRva:off,arg0:a0,arg1:a1,arg2:a2,arg0Seen:c0,arg1Seen:c1,sp:String(this.context.sp),frames});
  }}));}
  armed=true;log('town-avatar-correlation-armed',{moduleSize:m.size,hookCount:OFFSETS.length,hooks:OFFSETS});return true;
 }catch(e){failed=true;log('town-avatar-correlation-failed',{reason:String(e.message||e)});return false;}}
 function start(){if(armed||failed||timer)return;if(arm())return;timer=setInterval(()=>{ticks++;if(arm()||failed||ticks>=480){clearInterval(timer);timer=null;}},250);}
 function dispose(){if(timer)clearInterval(timer);timer=null;for(const l of listeners.splice(0)){try{l.detach();}catch(_){}}}
 return Object.freeze({start,arm,dispose,status:()=>({armed,failed,readOnly:true,ticks,seq,objects:counts.size})});
})();try{globalThis.SAOMDP439TownAvatarCorrelation.start();}catch(_){}
