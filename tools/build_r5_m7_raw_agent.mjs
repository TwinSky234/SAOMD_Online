/* M7 source-only loader correction. No APK packaging, device or backend I/O.
 * The proven K1 bytes remain the raw parent script. Optional Java/native
 * code is parsed/evaluated ONLY after K1 init has registered its observer.
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import vm from 'node:vm';
import {fileURLToPath} from 'node:url';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
export const K1_SHA='9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34';
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const read=p=>fs.readFileSync(path.join(ROOT,p),'utf8');

export function optionalSource(javaBundle){
  // esbuild IIFE defines this name in the isolated eval's lexical scope.
  new vm.Script(javaBundle);
  const validator=read('client/r5_authenticated_snapshot_contract.mjs')
    .replace('export function validateR5Snapshot(','function validateR5Snapshot(');
  const gate=read('client/r5_k2_verified_starter_gate.mjs')
    .replace('export function resolveK2SingleStarter(','function resolveK2SingleStarter(');
  const addon=read('client/r5_k2_native_starter_level_source.js');
  const marker='// Preserve every original K1 source hook/boot rule.';
  if(addon.split(marker).length!==2)throw Error('K2 lifecycle boundary changed');
  const result=[javaBundle,'const Java=SAOMDM7Java.default;',validator,
    read('client/r5_original_v05a_bridge_source.js'),gate,
    addon.slice(0,addon.indexOf(marker))].join('\n');
  new vm.Script(result);
  return result;
}

export function assembleRawAgent(optional){
  const k1=read('client/r5_kirito_only_dummy_bootstrap_pilot.js');
  if(sha(k1)!==K1_SHA)throw Error('Proven K1 source changed');
  // A string boundary is deliberate: even a syntax/evaluation error in an
  // optional dependency cannot prevent parsing or initializing the parent.
  const source=k1+'\n'+`{
 const original=Object.assign({},rpc.exports);
 let started=false,closed=false,addon=null,optionalState='not-started';
 function report(event){console.log('SAOMD_R5M7 '+JSON.stringify({event}));}
 rpc.exports.init=function(stage){
   if(started||closed)return;
   started=true;
   original.init(stage);
   // A pending module observer is valid; a rejected K1 architecture is not.
   if(disposed){optionalState='k1-unavailable';report(optionalState);return;}
   optionalState='loading';
   report('k1-init-completed-before-optional-evaluation');
   try{
     // Direct eval retains access to the original K1 lexical state required
     // by the native add-on. No downloaded or user-provided runtime code.
     eval(${JSON.stringify(optional)});
     addon=globalThis.SAOMDR5K2StarterLevel;
     if(!addon||typeof addon.armNative!=='function')throw Error('addon absent');
     addon.armNative();
     addon.armBridge();
     optionalState='evaluated';
     report('optional-evaluation-completed');
   }catch(_){
     optionalState='unavailable-k1-retained';
     try{if(addon)addon.dispose();}catch(_){}
     report(optionalState);
   }
 };
 rpc.exports.status=function(){return {
   k1:original.status(),k2:addon?addon.status():null,
   loader:{format:'raw-script',optionalState,deviceVerified:false,
     fullOwnedRosterImplemented:false,readyForUserApkInstall:false}
 };};
 rpc.exports.dispose=function(){
   if(closed)return;closed=true;
   try{if(addon)addon.dispose();}finally{original.dispose();}
 };
}
`;
  new vm.Script(source);
  return {source,sha256:sha(source),k1Sha256:K1_SHA,format:'raw-script',
    signedApkBuilt:false,deviceVerified:false,fullOwnedRosterImplemented:false};
}

if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  const [bundle,out,...rest]=process.argv.slice(2);
  if(!bundle||!out||rest.length)throw Error('Usage: node tools/build_r5_m7_raw_agent.mjs <java-iife.js> <NEW agent.js>');
  const result=assembleRawAgent(optionalSource(fs.readFileSync(bundle,'utf8')));
  fs.writeFileSync(out,result.source,{flag:'wx'});
  console.log(JSON.stringify({...result,source:undefined},null,2));
}
