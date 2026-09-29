#!/usr/bin/env node
/* Deterministic, SOURCE-ONLY R5 Frida bundle assembler. Never calls adb,
 * signs/installs an APK, accesses Supabase, reads credentials or changes saves.
 * Example:
 *   node tools/build_r5_integrated_source.mjs --out /tmp/saomd-r5-source.js
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {validateOriginalKiritoStatEvidence} from '../client/r5_original_kirito_stat_reference.mjs';

const here=path.dirname(fileURLToPath(import.meta.url));
const root=path.resolve(here,'..');
const names=[
 'client/r5_authenticated_snapshot_contract.mjs',
 'client/r5_native_identity_contract.mjs',
 'client/r5_native_scene_view.mjs',
 'client/r5_formation_action_plan.mjs',
 'client/r5_native_formation_intent.mjs',
 'client/r5_original_native_reader_source.js',
 'client/r5_original_v05a_bridge_source.js',
 'client/r5_original_kirito_stat_reference.mjs',
 'docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json',
 'client/r5_combined_native_source_pilot.js',
];
const fail=why=>{throw Error('R5 source-only builder STOP: '+why);};
const sha=value=>crypto.createHash('sha256').update(value).digest('hex');
export function assembleR5NativeSource(read=(relative)=>fs.readFileSync(path.join(root,relative),'utf8')){
 const inputs=names.map(name=>({name,content:read(name)}));
 const validator=inputs[0].content;
 if((validator.match(/\bexport function validateR5Snapshot\b/g)||[]).length!==1||
    /^\s*import\s/m.test(validator)||
    (validator.match(/\bexport\s/g)||[]).length!==1)
   fail('unexpected original owned-profile validator exports/imports');
 const plain=validator.replace(/\bexport function validateR5Snapshot\b/,
   'function validateR5Snapshot');
 if(plain===validator||!plain.includes('originalV05aVerifierPassed:true'))
  fail('no pinned complete original verifier gate');
 for(const item of inputs){
  if(!item.content||item.content.includes('\u0000'))fail('missing/corrupt '+item.name);
  if(/child_process|adb\.exe|install-multiple|delete from saomd|POST \/v1\/gacha/i.test(item.content))
   fail('source builder includes device/write capability');
 }
 const identity=inputs[1].content;
 const scene=inputs[2].content;
 const formation=inputs[3].content;
 const nativeFormation=inputs[4].content;
 const native=inputs[5].content;
 const bridge=inputs[6].content;
 const statResearch=inputs[7].content;
 const statProofInput=inputs[8].content;
 const combined=inputs[9].content;
 let originalKiritoProof;
 try{
  originalKiritoProof=JSON.parse(statProofInput);
  const checked=validateOriginalKiritoStatEvidence(originalKiritoProof);
  if(checked.masterId!==11001||checked.rarity!==1||
     checked.playableLevel1FormulaVerified!==false||
     checked.nativeGameplayWritesAuthorized!==false)
   fail('original static stat source cannot certify gameplay or different master');
 }catch(_){fail('pinned original Kirito11001 CI source proof changed or incomplete');}
 const statPlain=statResearch
  .replace('export const R5_ORIGINAL_KIRITO_REFERENCE=',
   'const R5_ORIGINAL_KIRITO_REFERENCE=')
  .replace('export function validateOriginalKiritoStatEvidence(',
   'function validateOriginalKiritoStatEvidence(')
  .replace('export function prepareOwnedKiritoStatResearch(',
   'function prepareOwnedKiritoStatResearch(');
 if(statPlain===statResearch||/^\s*import\s/m.test(statPlain)||
    /\bexport\s/.test(statPlain)||
    !statPlain.includes('function validateOriginalKiritoStatEvidence(')||
    !statPlain.includes('function prepareOwnedKiritoStatResearch(')||
    !statPlain.includes('sourceStatBaseValueIsActualPlayableLevel1:false')||
    !statPlain.includes('completeNativeLevelHydrationImplemented:false'))
  fail('original 955-character Kirito stat source cannot be safely embedded');
 // Native catalogue identity and scene display projections are pure ESM.
 // Embed them into SMALL ISOLATED lexical closures, not the same scope as
 // the original validator or Frida hooks (all modules declare own helpers).
 const identityImportless=identity
  .replace('export const R5_NATIVE_IDENTITY_DERIVATION=',
    'const R5_NATIVE_IDENTITY_DERIVATION=')
  .replace('export function bindR5NativeIdentities(',
    'function bindR5NativeIdentities(');
 const sceneImportless=scene
  .replace("import {bindR5NativeIdentities} from './r5_native_identity_contract.mjs';",'')
  .replace('export function buildR5NativeSceneView(',
    'function buildR5NativeSceneView(')
  .replace('export function resolveR5OwnedCharacterDetail(',
    'function resolveR5OwnedCharacterDetail(');
 const formationPlain=formation
  .replace('export function planR5PartyChange(','function planR5PartyChange(')
  .replace('export function planR5FavoriteChange(','function planR5FavoriteChange(');
 const nativeFormationPlain=nativeFormation
  .replace("import {bindR5NativeIdentities} from './r5_native_identity_contract.mjs';",'')
  .replace("import {planR5PartyChange,planR5FavoriteChange} from './r5_formation_action_plan.mjs';",'')
  .replace('export function planR5NativePartyConfirmation(',
    'function planR5NativePartyConfirmation(')
  .replace('export function planR5NativeFavouriteConfirmation(',
    'function planR5NativeFavouriteConfirmation(');
 if(formationPlain===formation||formationPlain.includes('export ')||
    !formationPlain.includes('function planR5PartyChange(')||
    !formationPlain.includes('function planR5FavoriteChange(')||
    /^\s*import\s/m.test(formationPlain)||
    nativeFormationPlain===nativeFormation||nativeFormationPlain.includes('export ')||
    /^\s*import\s/m.test(nativeFormationPlain)||
    !nativeFormationPlain.includes('function planR5NativePartyConfirmation(')||
    !nativeFormationPlain.includes('function planR5NativeFavouriteConfirmation('))
  fail('Native UI formation intent and revisioned request contract not safely embeddable');
 if(identityImportless===identity||
    identityImportless.includes('export ')||/^\\s*import\\s/m.test(identityImportless)||
    sceneImportless===scene||sceneImportless.includes('export ')||
    /^\\s*import\\s/m.test(sceneImportless)||
    !sceneImportless.includes('function buildR5NativeSceneView(')||
    !sceneImportless.includes('function resolveR5OwnedCharacterDetail('))
  fail('pure original-native identity/scene projection cannot be embedded safely');
 if(!native.includes('readMaster(original.add(0x18))')||
    !native.includes('original.add(0x10).readS32()')||
    !native.includes('count override DISABLED')||
    native.includes('this.context.x8=')||native.includes('this.context.x22='))
   fail('corrected original identities and disabled unsafe count override required');
 if(!bridge.includes('sameThreadVerified:true')||
    !bridge.includes('originalVerify.call(this,me,code,secret,prior)')||
    !bridge.includes('validateR5Snapshot('))
   fail('original v0.5a same-thread read-only verification not used');
 if(!combined.includes('args[1]=emptyStorage.header')||
    !combined.includes('globalThis.SAOMDR5OriginalNativeReader')||
    !combined.includes('RVAS.globalAccessor')||
    !combined.includes('originalDirectCaller:0x11b9db4')||
    !combined.includes('directReturnSite:0x11b9db8')||
    !combined.includes('unprovenOtherDirectCaller:0x11b9ebc')||
    !combined.includes('originalDirectCallerPinned&&')||
    !combined.includes('pinOriginalDirectCopiedVectorCaller(mod)')||
    !combined.includes('scanAndIndexFromObservedAccessor(')||
    !combined.includes('unverifiedNativeCountMutationDisabled:true')||
    !combined.includes('readAuthenticatedScenes,readAuthenticatedCharacterDetail')||
    !combined.includes('readAuthenticatedStarterStatReference')||
    !combined.includes('globalThis.SAOMDR5OriginalKiritoStats')||
    !combined.includes('previewNativePartyConfirmation,previewNativeFavouriteConfirmation')||
    !combined.includes('nativePartyFavouriteConfirmationPlannerConnected:')||
    !combined.includes('actualNativeUiCoverageVerified:false')||
    combined.includes('this.context.x8=')||combined.includes('this.context.x22=')||
    combined.includes('RVAS.count'))
   fail('R5 must observe original read-only accessor, not mutate unverified count/roster');
 const result=[
  '/* AUTOGENERATED R5 SOURCE PILOT ONLY: not a signed APK or complete native UI. */',
  "'use strict';",
  '(function(){',
  plain,
  'globalThis.SAOMDR5NativeIdentityContract=(function(){',
  identityImportless,
  'return Object.freeze({bindR5NativeIdentities,R5_NATIVE_IDENTITY_DERIVATION});',
  '})();',
  'globalThis.SAOMDR5NativeSceneProjection=(function(){',
  'const {bindR5NativeIdentities}=globalThis.SAOMDR5NativeIdentityContract;',
  sceneImportless,
  'return Object.freeze({buildR5NativeSceneView,resolveR5OwnedCharacterDetail});',
  '})();',
  'globalThis.SAOMDR5FormationActionPlan=(function(){',
  formationPlain,
  'return Object.freeze({planR5PartyChange,planR5FavoriteChange});',
  '})();',
  'globalThis.SAOMDR5NativeFormationIntent=(function(){',
  'const {bindR5NativeIdentities}=globalThis.SAOMDR5NativeIdentityContract;',
  'const {planR5PartyChange,planR5FavoriteChange}=globalThis.SAOMDR5FormationActionPlan;',
  nativeFormationPlain,
  'return Object.freeze({planR5NativePartyConfirmation,planR5NativeFavouriteConfirmation});',
  '})();',
  'globalThis.SAOMDR5OriginalKiritoStats=(function(){',
  statPlain,
  'const PINNED_ORIGINAL_KIRITO_PROOF=Object.freeze('+JSON.stringify(originalKiritoProof)+');',
  'return Object.freeze({',
  '  source:()=>validateOriginalKiritoStatEvidence(PINNED_ORIGINAL_KIRITO_PROOF),',
  '  prepareOwnedKiritoStatResearch:(frame,view)=>'+
   'prepareOwnedKiritoStatResearch(frame,view,PINNED_ORIGINAL_KIRITO_PROOF)',
  '});',
  '})();',
  native,
  bridge,
  combined,
  '})();',
  ''
 ].join('\n\n');
 return Object.freeze({bundle:result,sha256:sha(result),
  components:Object.freeze(inputs.map(x=>Object.freeze({
   path:x.name,bytes:Buffer.byteLength(x.content),sha256:sha(x.content)
  }))),signed:false,installed:false,
  nativeAllScreensVerified:false,chargedScoutEnabled:false});
}
function main(args){
 if(args.length!==2||args[0]!=='--out'||!args[1])fail('expected --out <new-file.js>');
 const dest=path.resolve(args[1]);
 if(fs.existsSync(dest))fail('refusing to overwrite any existing file');
 if(!dest.endsWith('.js'))fail('source output must have a .js filename');
 const result=assembleR5NativeSource();
 fs.mkdirSync(path.dirname(dest),{recursive:true});
 fs.writeFileSync(dest,result.bundle,{flag:'wx',encoding:'utf8'});
 const report={kind:'R5 source-only deterministic JS bundle',sha256:result.sha256,
  bytes:Buffer.byteLength(result.bundle),components:result.components,
  signed:false,installed:false,nativeAllScreensVerified:false,
  scoutEnabled:false,backendWritten:false,
  releaseGate:'Original five character screens + native Level1 + Party/Favourite user UI unverified'};
 fs.writeFileSync(dest+'.json',JSON.stringify(report,null,2)+'\n',{flag:'wx',encoding:'utf8'});
 process.stdout.write('R5 source-only bundle: '+dest+'\nSHA256: '+result.sha256+
  '\nAPK signed: NO; Android install: NO; all-scene release ready: NO\n');
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url))main(process.argv.slice(2));
