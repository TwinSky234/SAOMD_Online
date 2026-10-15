'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const src=fs.readFileSync(path.join(__dirname,'../client/r5_owned_native_append_source.js'),'utf8');
const from=src.indexOf(' function publishScoutRecovery(plan){');
const to=src.indexOf(' function publishCachedOwnedProfile(profile){',from);
assert(from>=0&&to>from,'exact recovery function available');
const body=src.slice(from,to);
assert(body.includes('!Array.isArray(plan.newMasterIds))'),'arrays required');
assert(!body.includes('plan.newMasterIds.length<1'),'duplicate-only recovery must be accepted');
let harness=new Function(`let disposed=false,active=true,partialNativeMutationRisk=false;
let recoveryEpoch=0,published=null,completedEpoch=0,blockedEpoch=0;
const STARTER=11001,MAX=4096,publishCompactRegistry=()=>{},log=()=>{};
${body}
return {run:publishScoutRecovery,state:()=>published};`)();
const plan={scope:'r5-original-native-scout-delivery-plan',requestKey:'scout_test',
 expectedNativeCount:2,expectedNativeRows:[
 {masterId:11001,localId:1,backendOwnedId:1,expectedBackendLevel:70},
 {masterId:22001,localId:2,backendOwnedId:2,expectedBackendLevel:1}],
 newMasterIds:[]};
assert.equal(harness.run(plan),true);
assert.equal(harness.state().source,'scout-recovery');
assert.equal(harness.run({...plan,newMasterIds:[22001]}),true);
assert.throws(()=>harness.run({...plan,newMasterIds:[999999]}));
console.log('PASS: valid duplicate-only, new character, and invalid-owner cases');
