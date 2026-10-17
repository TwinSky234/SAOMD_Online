/* Experimental compiled frame wrapper; caller must validate the game image first. */
'use strict';
function installNativePartyFrame(game,env=globalThis){
  // Android must load this ARM64 library through its own loader. Calling
  // Module.load here faulted in BlueStacks/Houdini before configuration in V8.
  // Fail closed until a separately validated Android loading path is supplied.
  const mod=env.Process.getModuleByName('libsaomd_party_tick.so');
  const fn=(name,ret,args)=>new env.NativeFunction(mod.getExportByName(name),ret,args);
  const configure=fn('st_configure','int',['pointer','pointer','pointer','pointer','pointer']);
  const request=fn('st_request','int',['pointer']);
  const retire=fn('st_retire','void',['pointer']);
  const observe=fn('st_note_original_update','void',['pointer']);
  const target=game.base.add(0x15323f0);
  const original=env.Interceptor.replaceFast(target,mod.getExportByName('st_frame'));
  env.Interceptor.flush();
  try{
    if(configure(original,game.base.add(0xc9d434),game.base.add(0xc8a284),
       game.base.add(0xc8a300),game.base.add(0x2278718))!==1)throw Error('native frame configuration rejected');
  }catch(error){env.Interceptor.revert(target);env.Interceptor.flush();throw error;}
  return {request,retire,observe,module:mod,original,
    dispose(){env.Interceptor.revert(target);env.Interceptor.flush();}};
}
if(typeof module!=='undefined')module.exports={installNativePartyFrame};
