/* Source-only K2 Frida bundle assembler. NEVER talks to Android or backend.
 * Integrates original already-tested K1 native singleton constructor; original
 * v0.5a VERIFIED authenticated-profile bridge; the fail-closed singleton
 * Level1 policy; and original protected native writer K2 add-on.
 *
 * node tools/build_r5_k2_integrated_source.mjs --output <NEW .js path>
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const K1_HASH='9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34';
const COMPONENTS=Object.freeze([
  'client/r5_authenticated_snapshot_contract.mjs',
  'client/r5_original_v05a_bridge_source.js',
  'client/r5_kirito_only_dummy_bootstrap_pilot.js',
  'client/r5_k2_verified_starter_gate.mjs',
  'client/r5_k2_native_starter_level_source.js'
]);
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
function checkedContent(file){
  const full=path.join(ROOT,file),bytes=fs.readFileSync(full);
  if(!bytes.length||bytes.length>100000)throw Error('K2 missing/oversized source component '+file);
  if(file==='client/r5_kirito_only_dummy_bootstrap_pilot.js'&&hash(bytes)!==K1_HASH)
    throw Error('Refusing to modify proven installed original K1 source');
  return bytes.toString('utf8');
}
export function buildK2Source(){
  let [validator,bridge,k1,gate,k2]=COMPONENTS.map(checkedContent);
  if(!validator.includes('export function validateR5Snapshot(')||
     !bridge.includes('globalThis.SAOMDR5OriginalVerifierBridge=')||
     !k1.includes("const VERSION='r5-k1-one-original-kirito-boot-source-pilot'")||
     !gate.includes('export function resolveK2SingleStarter(')||
     !k2.includes('globalThis.SAOMDR5K2StarterLevel='))
    throw Error('K2 original verifier/bootstrap/source contract drifted');
  validator=validator.replace('export function validateR5Snapshot(','function validateR5Snapshot(');
  gate=gate.replace('export function resolveK2SingleStarter(','function resolveK2SingleStarter(');
  if(validator.includes('export ')||gate.includes('export '))
    throw Error('Unexpected module-export statement in Frida bundle');
  const source=[
    '/* R5 K2 UNINSTALLED integrated source; original K1 pinned and unchanged. */',
    validator,bridge,k1,gate,k2,''
  ].join('\n');
  if(source.match(/rpc\.exports\s*=/g)?.length!==1||
     !source.includes('k1Init(stage);')||
     !source.includes('k1Dispose();')||
     !source.includes('originalLevelSet(character,authorisation.level);')||
     source.includes('/v1/gacha/draw')||source.includes('pm clear')||
     source.includes('Interceptor.replace(')||source.includes('Memory.patchCode('))
    throw Error('K2 assembled native/credential/installer source is out of scope');
  return Object.freeze({source,sha256:hash(Buffer.from(source)),
    installedWorkingK1Sha256:K1_HASH,
    components:Object.freeze(COMPONENTS.map(file=>Object.freeze({
      path:file,sha256:hash(fs.readFileSync(path.join(ROOT,file)))
    }))),newSignedApkBuilt:false,apkInstalled:false});
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  if(process.argv.length!==4||process.argv[2]!=='--output')
    throw Error('Usage: node tools/build_r5_k2_integrated_source.mjs --output <NEW .js>');
  const target=path.resolve(process.argv[3]),result=buildK2Source();
  if(!target.endsWith('.js')||fs.existsSync(target)||!fs.existsSync(path.dirname(target)))
    throw Error('K2 output must be a NEW .js file under an EXISTING directory');
  fs.writeFileSync(target,result.source,{encoding:'utf8',flag:'wx'});
  console.log(JSON.stringify({...result,source:undefined,output:target},null,2));
  console.log('PASS: source-only K2 integration; no signed APK or game change.');
}
