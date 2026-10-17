/* Experimental compiled frame wrapper; caller must validate the game image first. */
'use strict';
function installNativePartyFrame(game,env=globalThis,passthrough=false,report=()=>{}){
  // Android must load this ARM64 library through its own loader. Calling
  // Module.load here faulted in BlueStacks/Houdini before configuration in V8.
  // Fail closed until a separately validated Android loading path is supplied.
  const mod=env.Process.getModuleByName('libsaomd_party_tick.so');
  const fn=(name,ret,args)=>new env.NativeFunction(mod.getExportByName(name),ret,args);
  const configure=fn('st_configure','int',['pointer','pointer','pointer','pointer','pointer']);
  const configurePass=fn('st_configure_passthrough','int',['pointer']);
  const bind=fn('st_bind_renderer','int',['pointer']);
  const request=fn('st_request','int',['pointer']);
  const retire=fn('st_retire','void',['pointer']);
  const observe=fn('st_note_original_update','void',['pointer']);
  const original=game.base.add(0x15323f0),init=game.base.add(0x152eb40);
  for(const [target,expected] of [[original,'fd7bbfa9fd030091a7020b94'],[init,'f85fbca9f65701a9f44f02a9']]){
    const prefix=Array.from(new Uint8Array(target.readByteArray(12)),x=>x.toString(16).padStart(2,'0')).join('');
    if(prefix!==expected)
      throw Error('JNI entrypoint prefix mismatch');
  }
  const result=passthrough?configurePass(original):
    configure(original,game.base.add(0xc9d434),game.base.add(0xc8a284),game.base.add(0xc8a300),game.base.add(0x2278718));
  if(result!==1)throw Error('native frame configuration rejected');
  // Cold initialization callback supplies a valid, current JNI environment.
  // Render instructions are never patched. No JNIEnv is cached across threads.
  let attempted=false;
  const handle=env.Interceptor.attach(init,{onEnter(args){
    if(attempted)return;attempted=true;
    try{report(bind(args[0])===1?'jni-render-bound':'jni-render-bind-rejected');}
    catch(error){report('jni-render-bind-failed');}
  }});
  return {request,retire,observe,module:mod,original,
    dispose(){handle.detach();}};
}
if(typeof module!=='undefined')module.exports={installNativePartyFrame};
