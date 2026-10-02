import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const src=fs.readFileSync(new URL('../client/p436_registered_story_bridge.js',import.meta.url),'utf8');

test('P4.36 is database-authoritative and main-story scoped',()=>{
 assert.match(src,/registered-main-story-progress/);
 assert.match(src,/1001,1002,1003/);
 assert.match(src,/missionUnlockQuestId!==1002001/);
 assert.match(src,/quest_appearance\.required_cleared_quest/);
});

test('P4.36 replaces only original cleared-list result and Mission release 1',()=>{
 assert.match(src,/attach\(base,0xe28630/);
 assert.match(src,/attach\(base,0xdeffb4/);
 assert.match(src,/if\(this\.releaseId!==1\)return/);
 assert.match(src,/result\.replace\(ptr\(unlocked\?1:0\)\)/);
});

test('P4.36 supports battle and Story completion through Java durable journal',()=>{
 assert.match(src,/submitStoryBattleClearFromNative/);
 assert.match(src,/submitStoryReadClearFromNative/);
 assert.match(src,/attach\(base,0xdf3174/);
 assert.match(src,/Math\.floor\(s\.lastStageId\/100\)/);
 assert.match(src,/s\.saveSeen&&s\.postSaveClear1/);
});

test('P4.36 keeps startup free of custom Java and direct LocalStorage access',()=>{
 const tail="   installed=true;\n   log('bridge-ready'";
 const install=src.lastIndexOf('   installed=true;');
 const ready=src.indexOf("   log('bridge-ready'",install);
 assert.ok(install>=0&&ready>install);
 assert.ok(src.includes(tail));
 const startup=src.slice(install,ready);
 assert.doesNotMatch(startup,/startSync\(|snapshot\(|callObject\(|callBoolean\(/);
 assert.doesNotMatch(src,/releaseId_1|0xfc4e0c|0x180f85c/i);
 assert.match(src,/directLocalStorage:false/);
});

test('P4.36 exact callback fingerprints match proven build555',()=>{
 for(const [off,bytes] of [
  ['0xe28630','fa67bba9f85f01a9f65702a9f44f03a9'],
  ['0xdf3174','fc6fbba9f85f01a9f65702a9f44f03a9'],
  ['0xdd48a4','f657bda9f44f01a9fd7b02a9fd830091'],
  ['0xdeffb4','f44fbea9fd7b01a9fd430091f303012a']
 ]) {
  assert.ok(src.includes(`[${off},'${bytes}']`),off);
 }
});

test('P4.36 fail-closes cleared list to zero instead of exposing DummyDriver clears',()=>{
 assert.match(src,/cleared-list-fail-closed/);
 assert.match(src,/vector\.add\(8\)\.writePointer\(begin\)/);
 assert.match(src,/args\[2\]\.writeU8\(1\)/);
});


test('P4.36 resolves gateway through app ClassLoader when raw FindClass cannot',()=>{
 assert.match(src,/android\/app\/ActivityThread/);
 assert.match(src,/currentApplication/);
 assert.match(src,/getClassLoader/);
 assert.match(src,/ClassLoader\.loadClass|loadClass/);
 assert.match(src,/org\.cocos2dx\.lib\.SaomdStandaloneScoutGateway/);
 assert.match(src,/jniFn\(jni,167,'pointer'/);
 assert.match(src,/callObjectA\(env,loader,loadClass,callArgs\)/);
});
