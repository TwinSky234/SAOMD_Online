'use strict';
const write=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
const tag=Memory.allocUtf8String('SAOMD_JNI_FRAME');
try{
  const bridge=Process.getModuleByName('libsaomd_party_tick.so');
  const count=new NativeFunction(bridge.getExportByName('st_native_frames'),'ulong',[])();
  if(Number(count)!==0)throw Error('unexpected frame work');
  write(4,tag,Memory.allocUtf8String('PASS-android-dependency-load; nativeFrames=0'));
}catch(error){write(6,tag,Memory.allocUtf8String('FAIL-android-dependency-load: '+String(error)));}
