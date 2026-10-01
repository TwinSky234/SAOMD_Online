/* Build one raw Frida Gadget .js payload with byte-identical Android-tested K1
 * followed by the original authenticated verifier and N-owned native factory.
 * .mjs filenames here are NODE BUILD SOURCES, never the Gadget entrypoint.
 * No APK signing, installation, network or Android interaction occurs here.
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import vm from 'node:vm';
import {fileURLToPath} from 'node:url';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
export const K1_SHA='91ccd660c27e89780e3fa53aa6b401c2e98c488cbb2ea2d96e19b5488bf335e0';
const read=p=>fs.readFileSync(path.join(ROOT,p),'utf8');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');
function plainExport(file,from,to){
 const source=read(file);
 if(source.split(from).length!==2)throw Error('owned native dependency export drift: '+file);
 return source.replace(from,to);
}
export function assembleOwnedRawSource(javaIife){
 if(typeof javaIife!=='string'||javaIife.length<1000||
    !javaIife.includes('SAOMDM7Java'))
  throw Error('locked Frida 17 Java IIFE required');
 new vm.Script(javaIife);
 const k1=read('client/r5_kirito_only_dummy_bootstrap_pilot.js');
 const actualK1Sha=sha(k1);
 if(actualK1Sha!==K1_SHA)
  throw Error('proven original K1 source SHA changed; actual='+actualK1Sha);
 const optional=[
  javaIife,
  'const Java=SAOMDM7Java.default;',
  plainExport('client/r5_authenticated_snapshot_contract.mjs',
   'export function validateR5Snapshot(','function validateR5Snapshot('),
  plainExport('client/r5_owned_native_roster_plan.mjs',
   'export function planOwnedNativeRoster(','function planOwnedNativeRoster('),
  read('client/native_codec.js'),
  read('client/r5_original_v05a_bridge_source.js'),
  read('client/r5_owned_native_append_source.js')
 ].join('\n');
 new vm.Script(optional);
 // The raw, proven K1 parser/initialisation is isolated from optional content
 // by a string boundary. An error in optional Java/native setup retains K1.
 const source=k1+'\n'+`{
 const original=Object.assign({},rpc.exports);
 let started=false,closed=false,addon=null,optionalState='not-started';
 function report(event){
  const payload=JSON.stringify({event});
  try{
   const logger=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
    'int',['int','pointer','pointer']);
   logger(4,Memory.allocUtf8String('SAOMD_R5_OWNED_LOADER'),Memory.allocUtf8String(payload));
  }catch(_){console.log('SAOMD_R5_OWNED_LOADER '+payload);}
 }
 rpc.exports.init=function(stage){
  if(started||closed)return;
  started=true;
  original.init(stage);
  if(disposed){optionalState='k1-unavailable';report(optionalState);return;}
  optionalState='loading';
  report('k1-init-completed-before-owned-optional-evaluation');
  try{
   eval(${JSON.stringify(optional)});
   addon=globalThis.SAOMDR5OwnedNativeHydrator;
   if(!addon||typeof addon.armNative!=='function'||
      typeof addon.armBridge!=='function')throw Error('owned addon missing');
   addon.armNative();
   report('owned-native-arm-returned');
   report('owned-java-bridge-arm-enter');
   addon.armBridge();
   optionalState='evaluated';
   report('owned-optional-evaluation-completed');
  }catch(_){
   optionalState='unavailable-k1-retained';
   try{if(addon)addon.dispose();}catch(_){}
   report(optionalState);
  }
 };
 rpc.exports.status=function(){return {
  k1:original.status(),owned:addon?addon.status():null,
  loader:{format:'raw-script',entry:'libsaomd_boot.js.so',
   optionalState,actualAndroidVerified:false,completeZipReady:false}
 };};
 rpc.exports.dispose=function(){
  if(closed)return;closed=true;
  try{if(addon)addon.dispose();}finally{original.dispose();}
 };
}`;
 new vm.Script(source);
 if(!source.startsWith(k1)||source.startsWith('📦')||
    !source.includes('k1-init-completed-before-owned-optional-evaluation')||
    !source.includes('SAOMDR5OwnedNativeHydrator'))
  throw Error('raw executable lost original K1 or owned factory');
 return Object.freeze({source,sha256:sha(source),originalK1Sha256:K1_SHA,
  executableType:'raw-js-not-frida-compiled-vfs',notAnApk:true,
  androidVerified:false,partyFavouriteIntegrated:false});
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const [bundle,out,...other]=process.argv.slice(2);
 if(!bundle||!out||other.length||!out.endsWith('.js'))
  throw Error('Usage: node tools/build_r5_owned_raw_agent.mjs <java-iife.js> <NEW raw-agent.js>');
 const result=assembleOwnedRawSource(fs.readFileSync(bundle,'utf8'));
 fs.writeFileSync(out,result.source,{flag:'wx'});
 console.log(JSON.stringify({...result,source:undefined},null,2));
}
