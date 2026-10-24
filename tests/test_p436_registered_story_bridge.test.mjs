import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const src=fs.readFileSync(new URL('../client/p436_registered_story_bridge.js',import.meta.url),'utf8').replace(/\r\n/g,'\n');

const catalog=JSON.parse(fs.readFileSync(new URL('../generated/story_objective_catalog.json',import.meta.url),'utf8')).levels;
const evaluateVM=(code,context={})=>vm.runInNewContext(code,{STORY_OBJECTIVES:catalog,...context});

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
 assert.match(src,/Math\.floor\(stage\/100\)/);
 assert.match(src,/s\.serializedQuestClear===1/);
 assert.match(src,/matchingResultObject\(base,result,info\)/);
});

test('completed serialized quest is accepted without the unrelated post-save flag',()=>{
 const begin=src.indexOf(' function battleClearEvidence('),end=src.indexOf(' function matchingNativeResult(',begin);
 const evidence=evaluateVM('const MAX_SUCCESS_WINDOW_MS=30000;'+src.slice(begin,end)+';battleClearEvidence');
 const saved={lastStageId:100100101,saveSeen:true,saveAt:1000,serializedQuestClear:1,postSaveClear1:false};
 assert.equal(evidence(saved,1666).valid,true);
 assert.equal(evidence(saved,1666).questId,1001001);
 for(const bad of [
  {...saved,serializedQuestClear:0,postSaveClear1:true},
  {...saved,serializedQuestClear:2},
  {...saved,saveSeen:false},
  {...saved,lastStageId:null},
  {...saved,lastStageId:NaN},
 ])assert.equal(evidence(bad,1666).valid,false);
 assert.equal(evidence(saved,999).valid,false);
 assert.equal(evidence(saved,31001).valid,false);
});

test('result proof requires the saved quest, difficulty, positive time and successful rank',()=>{
 const begin=src.indexOf(' function matchingResultObject('),end=src.indexOf(' function verify(',begin);
 const matching=evaluateVM(src.slice(begin,end)+';matchingNativeResult');
 const values=new Map();
 class P{
  constructor(n){this.n=n;}add(n){return new P(this.n+n);}isNull(){return this.n===0;}
  equals(p){return this.n===p.n;}toString(){return String(this.n);}
  readPointer(){return new P(values.get(this.n)??0);}
  readU32(){return values.get(this.n)??0;}readU8(){return this.readU32();}readFloat(){return this.readU32();}
 }
 const base=new P(5000),api=new P(1000),info={questId:1002001,nativeStageId:100200101};
 const reset=()=>{values.clear();for(const [k,v] of [[1080,2000],[2032,0],[2040,3000],[3000,5000+0x21dca48],[3000+0x68,1002001],[3000+0x6c,1],[3000+0x70,1.6],[3000+0x78,1]])values.set(k,v);};
 reset();assert.equal(matching(base,api,info),true);
 // The final scene phase can end in 02 while the result is Normal difficulty.
 assert.equal(matching(base,api,{...info,nativeStageId:100200102}),true);
 for(const [offset,value] of [[0x68,1001001],[0x6c,3],[0x70,0],[0x70,NaN],[0x78,0],[0x78,5],[0,123]]){
  reset();values.set(3000+offset,value);assert.equal(matching(base,api,info),false);
 }
 reset();values.set(2032,1);values.set(2000,2000);assert.equal(matching(base,api,info),false);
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


test('asynchronous clear waits for both original acknowledgements, regardless of order',()=>{
 const begin=src.indexOf(' function battleClearEvidence('),end=src.indexOf(' function journalAcknowledged(',begin);
 const ready=evaluateVM('const MAX_SUCCESS_WINDOW_MS=30000;'+src.slice(begin,end)+';acknowledgedClear');
 const p={lastStageId:100200102,saveSeen:true,saveAt:1000,serializedQuestClear:1};
 assert.equal(ready(p,2000),false);
 assert.equal(ready({...p,saveAcknowledged:true},2000),false);
 assert.equal(ready({...p,resultMatched:true},2000),false);
 assert.equal(ready({...p,resultMatched:true,saveAcknowledged:true},2000),true);
 assert.equal(ready({...p,resultMatched:true,saveAcknowledged:true},31001),false);
 assert.match(src,/pendingByApi.get\(this.key\)!==this.pending/);
 assert.match(src,/attach\(base,0xe3cb60/);
 assert.match(src,/attach\(base,0xe3c86c/);
});


test('chapter catalogue covers all 249 original story quests without mixing event worlds',()=>{
 const catalogue=JSON.parse(src.match(/const MAIN_CHAPTERS=Object.freeze\((\{[^;]+\})\);/)[1]);
 const ids=Object.values(catalogue).flat();
 assert.equal(ids.length,249);assert.equal(new Set(ids).size,249);
 assert.deepEqual(catalogue['1001'],[1001001]);
 assert.ok(catalogue['1002'].includes(1002001));
 assert.ok(!ids.includes(3001001));
 assert.match(src,/attach\(base,0xdb34a8/);
 assert.doesNotMatch(src,/attach\(base,0xba3f5c/);
});

test('native projection replaces story clears idempotently and retains unrelated event vectors',()=>{
 const catalogue=JSON.parse(src.match(/const MAIN_CHAPTERS=Object.freeze\((\{[^;]+\})\);/)[1]);
 const chapterMap=new Map();for(const [c,qs] of Object.entries(catalogue))for(const q of qs)chapterMap.set(q,Number(c));
 const mem=new Map(),vectors=new Map();let next=10000;
 class P{
  constructor(n){this.n=n;}equals(p){return this.n===p.n;}toString(){return String(this.n);}add(x){return new P(this.n+x);}sub(p){return {toUInt32:()=>this.n-p.n};}
  readPointer(){return new P(mem.get(this.n)??0);}writePointer(p){mem.set(this.n,p.n);}
  readU32(){return mem.get(this.n)??0;}writeU32(n){mem.set(this.n,n);}
 }
 const alloc=n=>{const p=new P(next);next+=Math.max(32,n);return p;};
 const nativeChapterVector=(_api,key)=>{
  const c=key.readU32();if(!vectors.has(c)){
   const v=alloc(24),data=alloc(4096);v.writePointer(data);v.add(8).writePointer(data);v.add(16).writePointer(data.add(4096));vectors.set(c,v);
  }return vectors.get(c);
 };
 let appendCalls=0;
 const append=(v,value)=>{appendCalls++;const end=v.add(8).readPointer();end.writeU32(value.readU32());v.add(8).writePointer(end.add(4));};
 const begin=src.indexOf('   function projectNativeClears('),end=src.indexOf('   const recordDiagnostics=',begin);
 const project=evaluateVM(src.slice(begin,end)+';projectNativeClears',{
  Memory:{alloc},projectionState:new Map(),questChapter:chapterMap,MAIN_CHAPTERS:catalogue,nativeChapterVector,nativeAppendClear:append
 });
 const key=alloc(4),value=alloc(4);key.writeU32(9001);value.writeU32(4202021);append(nativeChapterVector(null,key),value);
 const contents=c=>{const v=vectors.get(c),start=v.readPointer().n,end=v.add(8).readPointer().n;return Array.from({length:(end-start)/4},(_,i)=>mem.get(start+i*4));};
 project(new P(1000),{cleared:[1001001,1002001]});
 assert.deepEqual(contents(1001),[1001001]);assert.deepEqual(contents(1002),[1002001]);
 project(new P(1000),{cleared:[1001001,1002001]});
 assert.deepEqual(contents(1002),[1002001]);assert.deepEqual(contents(9001),[4202021]);
 project(new P(1000),{cleared:[1001001]});
 project(new P(1000),{cleared:[1001001,1002001]});
 assert.equal(appendCalls,1,'spare native capacity must not use the reallocation-only helper');
 assert.throws(()=>project(new P(1000),{cleared:[4202021]}),/outside pinned/);
 assert.deepEqual(contents(1001),[1001001]);
});


test('saved clears never manufacture a different difficulty or bonus objectives',()=>{
 const begin=src.indexOf(' function parseEnvelope('),end=src.indexOf(' function snapshot(',begin);
 const parse=evaluateVM(src.slice(begin,end)+';parseEnvelope',{
  MAX_MAIN_QUESTS:300,MAIN_MIN:1001001,MAIN_MAX:1044004,
  validateIds:x=>x
 });
 const progress={version:1,scope:'registered-main-story-progress',build:555,complete:true,
  worldIds:[1001,1002,1003],missionUnlockQuestId:1002001,missionUnlocked:false,
  clearedQuestIds:[1001001],unlockedQuestIds:[1001001,1002001],lockedQuestIds:[],
  unlockedStageIds:[10010011,10010012,10020011],clearedBattleStageIds:[100100101]};
 const envelope=p=>JSON.stringify({cached:true,progress:p});
 const p=parse(envelope(progress));assert.equal(p.battleStages[0],100100101);
 assert.ok(!p.battleStages.includes(100100102));
 for(const stages of [[100200101],[100100103],[100100101,100100101]])
  assert.throws(()=>parse(envelope({...progress,clearedBattleStageIds:stages})),/saved battle stages/);
 assert.doesNotMatch(src.slice(src.indexOf(' function projectQuestRecord('),src.indexOf(' function verify(')),/add\(0x1a\)\.write/);
 assert.match(src,/if\(!end.equals\(cap\)\)/);
});


test('single displayed quest receives matched saved counters and leaves bonuses and other difficulties unchanged',()=>{
 const begin=src.indexOf(' function projectQuestRecord('),end=src.indexOf(' function verify(',begin);
 const project=evaluateVM(src.slice(begin,end)+';projectQuestRecord');
 const bytes=Buffer.alloc(0x60,0xa5);
 class P{
  constructor(off=0){this.off=off;}isNull(){return false;}add(n){return new P(this.off+n);}
  readU32(){return bytes.readUInt32LE(this.off);}readU8(){return bytes[this.off];}
  writeU32(n){bytes.writeUInt32LE(n,this.off);}writeU8(n){bytes[this.off]=n;}
 }
 const progress={stages:[10010011,10010012,10020011],battleStages:[100100101]},known=new Set([1001001,1002001]);
 const reset=(qid=1001001,difficulty=1)=>{bytes.fill(0xa5);bytes.writeUInt32LE(qid);bytes[4]=difficulty;bytes[5]=1;bytes.writeUInt32LE(0,8);bytes.writeUInt32LE(0,12);};
 reset();assert.equal(project(new P(),progress,known,{questId:1001001,difficulty:1}),true);
 assert.equal(bytes.readUInt32LE(8),1);assert.equal(bytes.readUInt32LE(12),1);
 assert.equal(bytes[5],1);assert.ok(bytes.subarray(0x10).every(x=>x===0xa5));
 bytes.writeUInt32LE(8,8);bytes.writeUInt32LE(4,12);project(new P(),progress,known);
 assert.equal(bytes.readUInt32LE(8),8);assert.equal(bytes.readUInt32LE(12),4);
 reset(1001001,2);assert.equal(project(new P(),progress,known),false);assert.equal(bytes.readUInt32LE(12),0);
 reset();const previous=Buffer.from(bytes);assert.equal(project(new P(),progress,known,{questId:1002001,difficulty:1}),false);assert.deepEqual(bytes,previous);
 reset(4202021,1);const event=Buffer.from(bytes);assert.equal(project(new P(),progress,known),false);assert.deepEqual(bytes,event);
 assert.match(src,/attach\(base,0xdd3c48/);
});


test('observed Horunka objectives require exact fixed spawn coverage and retain individual failures',()=>{
 const begin=src.indexOf(' function verifiedHorunkaSlots('),end=src.indexOf(' function objectiveAccount(',begin);
 const slots=evaluateVM(src.slice(begin,end)+';verifiedHorunkaSlots');
 const info={questId:1001001,nativeStageId:100100101},run={elapsed:2.2479562759399414,deaths:0,stages:[100100101],enemies:[{stage:100100101,id:1,hp:0}]};
 const plain=(i,o)=>Array.from(slots(i,o));
 assert.deepEqual(plain(info,run),[1,2,3]);
 assert.deepEqual(plain(info,{...run,elapsed:61}),[2,3]);
 assert.deepEqual(plain(info,{...run,deaths:1}),[1,3]);
 assert.deepEqual(plain(info,{...run,enemies:[{stage:100100101,id:1,hp:1}]}),[1,2]);
 for(const bad of [{...run,elapsed:NaN},{...run,deaths:null},{...run,enemies:[]},{...run,enemies:[...run.enemies,...run.enemies]},{...run,stages:[100100101,100100102]},{...run,enemies:[{stage:100100101,id:1001,hp:0}]}])assert.deepEqual(plain(info,bad),[]);
 assert.deepEqual(plain({...info,nativeStageId:100100102},run),[]);
 assert.deepEqual(plain({...info,questId:1002001},run),[]);
});

test('bonus projection validates the whole existing tree before changing only earned boolean values',()=>{
 const begin=src.indexOf(' function projectBonusSlots('),end=src.indexOf(' function battleClearEvidence(',begin);
 const project=evaluateVM(src.slice(begin,end)+';projectBonusSlots');
 let bytes;
 class P{
  constructor(off=0){this.off=off;}isNull(){return this.off===0;}add(n){return new P(this.off+n);}toString(){return String(this.off);}
  readPointer(){return new P(Number(bytes.readBigUInt64LE(this.off)));}readU32(){return bytes.readUInt32LE(this.off);}readU8(){return bytes[this.off];}writeU8(n){bytes[this.off]=n;}
 }
 function reset(){
  bytes=Buffer.alloc(2048);bytes.writeUInt32LE(1001001,100);bytes[104]=1;bytes.writeUInt32LE(3,100+0x30);bytes.writeBigUInt64LE(500n,100+0x28);
  bytes.writeBigUInt64LE(600n,500);bytes.writeBigUInt64LE(700n,508);
  for(const [node,slot] of [[500,2],[600,1],[700,3]])bytes[node+0x19]=slot;
 }
 reset();let before=Buffer.from(bytes);assert.equal(project(new P(100),[1,3]),true);
 assert.equal(bytes[600+0x1a],1);assert.equal(bytes[700+0x1a],1);assert.equal(bytes[500+0x1a],0);
 before[600+0x1a]=1;before[700+0x1a]=1;assert.deepEqual(bytes,before);assert.equal(project(new P(100),[1,3]),true);assert.deepEqual(bytes,before);
 for(const mutate of [()=>{bytes[104]=3;},()=>bytes.writeUInt32LE(4202021,100),()=>{bytes[700+0x19]=2;},()=>bytes.writeBigUInt64LE(500n,600),()=>{bytes[700+0x1a]=2;}]){
  reset();mutate();before=Buffer.from(bytes);assert.equal(project(new P(100),[1,2,3]),false);assert.deepEqual(bytes,before);
 }
});


test('local objective files survive a fresh cache, isolate accounts and retain the old ledger on rename failure',()=>{
 const begin=src.indexOf('   const objectiveCache='),end=src.indexOf('   function projectLocalObjectives(',begin);
 const rulesBegin=src.indexOf(' function verifiedHorunkaSlots('),rulesEnd=src.indexOf(' function projectBonusSlots(',rulesBegin);
 const files=new Map();let renames=0,failRename=false;
 class File{
  constructor(path,mode){this.path=path;this.mode=mode;if(mode==='r'&&!files.has(path))throw Error('missing');if(mode==='w')files.set(path,'');}
  readText(n){return files.get(this.path).slice(0,n);}write(v){files.set(this.path,files.get(this.path)+v);}flush(){}close(){}
 }
 function NativeFunction(address){assert.equal(address,'rename');return (oldPath,newPath)=>{
  if(failRename)return -1;assert.ok(files.has(oldPath));files.set(newPath,files.get(oldPath));files.delete(oldPath);renames++;return 0;
 };}
 const load=()=>evaluateVM(src.slice(rulesBegin,rulesEnd)+';let localObjectives=null;'+src.slice(begin,end)+';({save:localObjectives.save,read:savedObjectiveSlots,path:objectivePath})',{
  NativeFunction,File,Module:{getGlobalExportByName:n=>n},Memory:{allocUtf8String:x=>x},log:()=>{}
 });
 let api=load();const a={playerId:'00000000-0000-0000-0000-000000000001',unlocked:[1001001]},b={...a,playerId:'00000000-0000-0000-0000-000000000002'};
 const info={questId:1001001,nativeStageId:100100101},run={elapsed:61,deaths:0,stages:[100100101],enemies:[{stage:100100101,id:1,hp:0,actualHp:0}]};
 assert.equal(api.save(a,info,run),true);assert.equal(renames,1);assert.deepEqual(Array.from(api.read(a)),[2,3]);
 api=load();assert.deepEqual(Array.from(api.read(a)),[2,3]);assert.deepEqual(Array.from(api.read(b)),[]);
 const old=files.get(api.path(a.playerId));failRename=true;
 assert.throws(()=>api.save(a,info,{...run,elapsed:2.2479562759399414}),/atomic rename/);assert.equal(files.get(api.path(a.playerId)),old);
 failRename=false;assert.equal(api.save(a,info,{...run,elapsed:2.2479562759399414}),true);assert.equal(renames,2);
 api=load();assert.deepEqual(Array.from(api.read(a)),[1,2,3]);assert.equal(api.save(a,info,run),true);assert.equal(renames,2);
 assert.equal(api.save({...a,playerId:'invalid'},info,run),false);assert.equal(renames,2);
 const other={questId:1002001,nativeStageId:100200101};
 const otherRun={elapsed:80,deaths:0,stages:[100200101,100200102],enemies:[{stage:100200101,id:1,actualHp:0},{stage:100200102,id:10,actualHp:0},{stage:100200102,id:11,actualHp:0}]};
 const unlocked={...a,unlocked:[1001001,1002001]};
 assert.equal(api.save(unlocked,other,otherRun),true);
 assert.deepEqual(Array.from(load().read(a,100200101)),[1,2,3]);
 assert.deepEqual(Array.from(load().read(a,100200102)),[]);
 assert.deepEqual(Array.from(load().read(a,100100101)),[1,2,3]);
 assert.equal(api.save(a,other,otherRun),false);
 files.set(api.path(b.playerId),files.get(api.path(a.playerId)));assert.throws(()=>load().read(b),/contract rejected/);
 assert.doesNotMatch(src,/getPreferenceBool|setPreferenceBool|flushPreferences|table\.add\(0x90\)/);
});


test('catalogue objectives use each difficulty threshold and exact live enemy coverage',()=>{
 const begin=src.indexOf(' function verifiedStorySlots('),end=src.indexOf(' function objectiveAccount(',begin);
 const slots=evaluateVM(src.slice(begin,end)+';verifiedStorySlots');
 const info={questId:1002001,nativeStageId:100200101};
 const observation={elapsed:80,deaths:0,stages:[100200101,100200102],enemies:[
  {stage:100200101,id:1,hp:0,actualHp:0},
  {stage:100200102,id:10,hp:0,actualHp:0},{stage:100200102,id:11,hp:0,actualHp:0}]};
 const plain=(i,o)=>Array.from(slots(i,o));
 assert.deepEqual(plain(info,observation),[1,2,3]);
 assert.deepEqual(plain(info,{...observation,elapsed:100}),[2,3]);
 assert.deepEqual(plain(info,{...observation,deaths:1}),[1,3]);
 assert.deepEqual(plain(info,{...observation,enemies:observation.enemies.slice(1)}),[1,2]);
 assert.deepEqual(plain(info,{...observation,enemies:[...observation.enemies.slice(0,2),{...observation.enemies[2],hp:0,actualHp:10}]}),[1,2]);
 assert.deepEqual(plain(info,{...observation,enemies:[...observation.enemies.slice(0,2),observation.enemies[1]]}),[1,2]);
 assert.deepEqual(plain({...info,nativeStageId:100200102},observation),[1,2]);
 assert.deepEqual(plain({...info,nativeStageId:420202101},observation),[]);
 assert.equal(Object.keys(catalog).length,274);
 assert.ok(Object.values(catalog).every(r=>r.objectives.length===3));
});

test('battle identity normalizes final phase using matched result difficulty',()=>{
 const begin=src.indexOf(' function battleClearEvidence('),end=src.indexOf(' function matchingResultObject(',begin);
 const evidence=evaluateVM('const MAX_SUCCESS_WINDOW_MS=30000;'+src.slice(begin,end)+';battleClearEvidence');
 const p={lastStageId:100200102,resultDifficulty:1,saveSeen:true,saveAt:1000,serializedQuestClear:1};
 assert.equal(evidence(p,2000).nativeStageId,100200101);
 assert.equal(evidence(p,2000).serializedStageId,100200102);
 assert.equal(evidence({...p,resultDifficulty:2},2000).nativeStageId,100200102);
});
