/* P4.38 READ-ONLY Town call-family probe. Exact SAOMD EU build555. */
'use strict';
globalThis.SAOMDP438TownFamilyProbe=(()=>{
 const TAG='SAOMD_TOWN_P438',LIB='libcocos2dcpp.so',SIZE=40330480;
 const OFFSETS=[16273544,16644144,16905856,16906328,16906496,16906664,16906832,16907000,16907168,16972216,16972312,18313508,20960340,20960940,20962468,20972328,23870428];
 const seen=new Set(),ls=[];let armed=false,failed=false,timer=null,ticks=0;
 function log(event,fields={}){const o={event,build:555,readOnly:true,...fields};try{const f=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);f(4,Memory.allocUtf8String(TAG),Memory.allocUtf8String(JSON.stringify(o)));}catch(_){try{console.log(TAG+' '+JSON.stringify(o));}catch(__){}}}
 function rva(m,p){try{const d=p.sub(m.base);return d.compare(ptr(0))>=0&&d.compare(ptr(m.size))<0?d.toUInt32():-1;}catch(_){return -1;}}
 function arm(){if(armed||failed)return armed;let m=null;try{m=Process.findModuleByName(LIB);}catch(_){}if(!m)return false;try{
  if(m.size!==SIZE)throw Error('exact build555 libcocos size mismatch');
  for(const off of OFFSETS){const at=m.base.add(off);ls.push(Interceptor.attach(at,{onEnter(args){const ret=rva(m,this.returnAddress);const key=off+':'+ret;if(seen.has(key))return;seen.add(key);let frames=[];try{frames=Thread.backtrace(this.context,Backtracer.ACCURATE).slice(0,18).map(p=>rva(m,p)).filter(x=>x>=0);}catch(_){}log('town-family-hit',{hookRva:off,returnRva:ret,arg0:String(args[0]),arg1:String(args[1]),arg2:String(args[2]),frames});}}));}
  armed=true;log('town-family-probe-armed',{moduleSize:m.size,hookCount:OFFSETS.length});return true;
 }catch(e){failed=true;log('town-family-probe-failed',{reason:String(e.message||e)});return false;}}
 function start(){if(armed||failed||timer)return;if(arm())return;timer=setInterval(()=>{ticks++;if(arm()||failed||ticks>=480){clearInterval(timer);timer=null;}},250);}
 function dispose(){if(timer)clearInterval(timer);timer=null;for(const l of ls.splice(0)){try{l.detach();}catch(_){}}}
 return Object.freeze({start,arm,dispose,status:()=>({armed,failed,readOnly:true,ticks,evidence:seen.size})});
})();try{globalThis.SAOMDP438TownFamilyProbe.start();}catch(_){}
