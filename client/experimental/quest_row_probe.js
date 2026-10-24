/* Read-only original quest-row counter and badge consumer trace. */
'use strict';
(()=>{
 const tag=Memory.allocUtf8String('SAOMD_QUEST_ROW'),frames=new Map(),rendering=new Map(),seen=new Set();
 let installed=false,writer=null;
 function log(event,data={}){
  try{
   if(!writer)writer=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
   writer(4,tag,Memory.allocUtf8String(JSON.stringify({event,readOnly:true,...data})));
  }catch(_){}
 }
 function bytes(p,n){return Array.from(new Uint8Array(p.readByteArray(n))).map(x=>x.toString(16).padStart(2,'0')).join('');}
 function visible(node,base){
  if(node.isNull())return {exists:false};
  const getter=node.readPointer().add(0x168).readPointer();
  const word=getter.readU32();
  if((word&0xffc003ff)>>>0===0x39400000&&getter.add(4).readU32()===0xd65f03c0){
   const offset=(word>>>10)&0xfff;return {exists:true,visible:!!node.add(offset).readU8()};
  }
  return {exists:true,getter:getter.sub(base).toString(),prefix:bytes(getter,12)};
 }
 Process.attachModuleObserver({onAdded(mod){
  if(installed||mod.name!=='libcocos2dcpp.so'||Process.arch!=='arm64')return;
  const base=mod.base,expected=[[19552656, '78174039680b40b9e86f00b9740f40b9'], [19562636, 'e09740f9080040f908b140f9da020034'],[0x16c7a78,'f44fbea9fd7b01a9fd43009128004039'],[0x12a8a1c,'e87b40b9e8000036e07340f9080040f9']];
  for(const [off,want] of expected)if(bytes(base.add(off),16)!==want){log('fingerprint-rejected',{offset:off});return;}
  Interceptor.attach(base.add(0x12a5990),{onEnter(){
   try{
    rendering.delete(Process.getCurrentThreadId());
    const quest=this.context.x27,qid=quest.readU32();
    if(qid<1001001||qid>1044004)return;
    const info={questId:qid,difficulty:quest.add(4).readU8(),playable:quest.add(5).readU8(),playCount:quest.add(8).readU32(),clearCount:quest.add(12).readU32(),bonusTotal:quest.add(0x30).readU32()};
    const id=Process.getCurrentThreadId();rendering.set(id,info);let stack=frames.get(id);if(!stack){stack=[];frames.set(id,stack);}stack.push(info);
    const key=JSON.stringify(['record',info]);if(!seen.has(key)){seen.add(key);log('row-record-read',info);}
   }catch(e){log('record-read-failed',{reason:String(e)});}
  }});
  Interceptor.attach(base.add(0x16c7a78),{onEnter(args){
   try{
    const info=rendering.get(Process.getCurrentThreadId());if(!info)return;
    const caller=this.returnAddress.sub(base).toUInt32();if(caller<0x12a49c4||caller>=0x12a932c)return;
    const value=args[1],first=value.readU8(),length=(first&1)?value.add(8).readU64().toNumber():first>>>1;
    if(length<1||length>256)return;
    const text=(first&1)?value.add(16).readPointer():value.add(1),asset=text.readUtf8String(length);
    if(!asset.startsWith('ui/quest/quest_selection_s/'))return;
    const data={...info,asset,caller:'0x'+caller.toString(16)},key=JSON.stringify(data);
    if(!seen.has(key)){seen.add(key);log('row-texture-selected',data);}
   }catch(e){log('texture-read-failed',{reason:String(e)});}
  }});
  Interceptor.attach(base.add(0x12a8a1c),{onEnter(){rendering.delete(Process.getCurrentThreadId());}});
  Interceptor.attach(base.add(0x12a808c),{onEnter(){
   try{
    const stack=frames.get(Process.getCurrentThreadId());if(!stack||!stack.length)return;
    const info=stack.pop(),sp=this.context.sp;
    const data={...info,clear:visible(sp.add(0xf8).readPointer(),base),complete:visible(sp.add(0x100).readPointer(),base),newBadge:visible(sp.add(0x108).readPointer(),base)};
    const key=JSON.stringify(['badges',data]);if(!seen.has(key)){seen.add(key);log('row-badge-state',data);}
   }catch(e){log('badge-read-failed',{reason:String(e)});}
  }});
  installed=true;log('probe-ready');
 }});
})();
