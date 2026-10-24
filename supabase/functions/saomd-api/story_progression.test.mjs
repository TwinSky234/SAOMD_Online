import test from 'node:test';
import assert from 'node:assert/strict';
import {
 STORY_WORLD_IDS,MISSION_UNLOCK_QUEST_ID,
 savedBattleStageIds,computeStoryProgress,validateStoryClearRequest,validateMainStoryClear,
 firstUnlockAppearance
} from './story_progression.mjs';

const battle=id=>({id,world_id:1001,type:'Quest',allowed_difficulties:[1,2]});

const rows=[
 {quest_id:1001001,stage_id:10010011,required_cleared_quest:0},
 {quest_id:1001001,stage_id:10010012,required_cleared_quest:1001001},
 {quest_id:1002001,stage_id:10020011,required_cleared_quest:1001001},
 {quest_id:1002001,stage_id:10020012,required_cleared_quest:1002001},
 {quest_id:1002002,stage_id:10020021,required_cleared_quest:1002001},
 {quest_id:1002002,stage_id:10020022,required_cleared_quest:1002002},
 {quest_id:1002003,stage_id:10020031,required_cleared_quest:1002002},
 {quest_id:1014003,stage_id:10140031,required_cleared_quest:1002003},
 {quest_id:1015001,stage_id:10150011,required_cleared_quest:1014003},
 {quest_id:1025002,stage_id:10250021,required_cleared_quest:1015001},
 {quest_id:1031001,stage_id:10310011,required_cleared_quest:1025002}
];

test('main story world scope is SAO/ALO/GGO only',()=>{
 assert.deepEqual(STORY_WORLD_IDS,[1001,1002,1003]);
});

test('fresh registered main story starts with Quest 1-1 only',()=>{
 const p=computeStoryProgress(rows,[]);
 assert.deepEqual(p.unlockedQuestIds,[1001001]);
 assert.deepEqual(p.unlockedStageIds,[10010011]);
 assert.equal(p.missionUnlocked,false);
 assert.equal(p.scope,'registered-main-story-progress');
});

test('Quest 1-1 battle clear opens Quest 2-1 while Mission stays locked',()=>{
 const p=computeStoryProgress(rows,[1001001]);
 assert.deepEqual(p.unlockedQuestIds,[1001001,1002001]);
 assert.equal(p.missionUnlocked,false);
});

test('Quest 2-1 battle clear unlocks next Story node and Mission',()=>{
 const p=computeStoryProgress(rows,[1001001,1002001]);
 assert.equal(MISSION_UNLOCK_QUEST_ID,1002001);
 assert.equal(p.missionUnlocked,true);
 assert.deepEqual(p.unlockedQuestIds,[1001001,1002001,1002002]);
});

test('story clear validates original type and canonical first appearance',()=>{
 const req={quest_id:1002002,native_stage_id:null,clear_kind:'story',
  request_key:'story_ABCDEFGHIJKLMNOPQRST'};
 const result=validateMainStoryClear(rows,[1001001,1002001],
  {id:1002002,world_id:1001,type:'Story'},req);
 assert.equal(result.canonicalStageId,10020021);
 assert.equal(result.questType,'Story');
 assert.throws(()=>validateMainStoryClear(rows,[1001001,1002001],
  {id:1002002,world_id:1001,type:'Story'},
  {...req,clear_kind:'battle',native_stage_id:100200201}),
  /clear kind does not match/);
});

test('battle clear requires native stage and original Quest type',()=>{
 const req={quest_id:1002001,native_stage_id:100200102,clear_kind:'battle',
  request_key:'story_QRSTUVWXYZabcdefghij'};
 const result=validateMainStoryClear(rows,[1001001],
  battle(1002001),req);
 assert.equal(result.canonicalStageId,10020011);
 assert.equal(result.request.nativeStageId,100200102);
 assert.throws(()=>validateStoryClearRequest({
  quest_id:1002001,clear_kind:'battle',request_key:'story_1234567890ABCDEFGHIJ'
 }),/battle clear requires native stage/);
});

test('battle runtime difficulty must exist in original quest_level',()=>{
 const good={quest_id:1002001,native_stage_id:100200102,clear_kind:'battle',
  request_key:'story_validDifficulty123456'};
 assert.doesNotThrow(()=>validateMainStoryClear(rows,[1001001],
  battle(1002001),good));
 assert.throws(()=>validateMainStoryClear(rows,[1001001],
  battle(1002001),
  {...good,native_stage_id:100200103,request_key:'story_badDifficulty1234567'}),
  /difficulty is not in original quest_level/);
 assert.throws(()=>validateMainStoryClear(rows,[1001001],
  {id:1002001,world_id:1001,type:'Quest'},good),
  /original battle difficulties missing/);
});

test('battle native stage must belong to the same quest id',()=>{
 const good={quest_id:1002001,native_stage_id:100200102,clear_kind:'battle',
  request_key:'story_stageBelongsQuest123'};
 assert.doesNotThrow(()=>validateMainStoryClear(rows,[1001001],
  battle(1002001),good));
 assert.throws(()=>validateMainStoryClear(rows,[1001001],
  battle(1002001),
  {...good,native_stage_id:100200202,request_key:'story_stageMismatchQuest12'}),
  /native battle stage does not belong/);
});

test('cannot clear locked later story node',()=>{
 const req={quest_id:1002003,native_stage_id:100200302,clear_kind:'battle',
  request_key:'story_1234567890abcdefghij'};
 assert.throws(()=>validateMainStoryClear(rows,[1001001],
  battle(1002003),req),/still locked/);
});

test('SAO -> ALO -> GGO cross-world prerequisites remain one chain',()=>{
 const p1=computeStoryProgress(rows,[1001001,1002001,1002002,1002003,1014003]);
 assert.ok(p1.unlockedQuestIds.includes(1015001));
 const p2=computeStoryProgress(rows,[1001001,1002001,1002002,1002003,1014003,1015001,1025002]);
 assert.ok(p2.unlockedQuestIds.includes(1031001));
});

test('event-world quest master is rejected even if id exists in supplied rows',()=>{
 const req={quest_id:1002001,native_stage_id:100200102,clear_kind:'battle',
  request_key:'story_eventWorldReject12345'};
 assert.throws(()=>validateMainStoryClear(rows,[1001001],
  {...battle(1002001),world_id:9001},req),/not in registered main story/);
});

test('first appearance rejects ambiguous non-self roots',()=>{
 assert.equal(firstUnlockAppearance(rows,1002001).stageId,10020011);
 const bad=[...rows,{quest_id:1002001,stage_id:10020013,required_cleared_quest:1001001}];
 assert.throws(()=>firstUnlockAppearance(bad,1002001),/exactly one first-unlock/);
});

test('clear request is strict and fail closed',()=>{
 assert.deepEqual(validateStoryClearRequest({
  quest_id:1001001,native_stage_id:100100102,clear_kind:'battle',
  request_key:'story_1234567890abcdefGHIJ'
 }),{questId:1001001,nativeStageId:100100102,clearKind:'battle',
     requestKey:'story_1234567890abcdefGHIJ'});
 assert.throws(()=>validateStoryClearRequest({
  quest_id:1001001,native_stage_id:100100102,clear_kind:'battle',request_key:'bad'
 }),/invalid clear request/);
 assert.throws(()=>validateStoryClearRequest({
  quest_id:1001001,native_stage_id:100100102,clear_kind:'battle',
  request_key:'story_1234567890abcdefGHIJ',force:true
 }),/unknown request field/);
});


test('saved battle stages preserve recorded difficulty and reject fabricated detail identities',()=>{
 const detail={quest_id:1001001,native_stage_id:100100101,clear_kind:'battle'};
 const p=computeStoryProgress(rows,[1001001],[detail]);
 assert.deepEqual(p.clearedBattleStageIds,[100100101]);
 assert.ok(!p.clearedBattleStageIds.includes(100100102));
 assert.deepEqual(savedBattleStageIds([1001001],[{...detail,clear_kind:'story',native_stage_id:null}]),[]);
 for(const bad of [
  {...detail,native_stage_id:100200101},{...detail,native_stage_id:100100103},
  {...detail,quest_id:1002001},{...detail,clear_kind:'story'},
 ])assert.throws(()=>savedBattleStageIds([1001001],[bad]));
 assert.throws(()=>savedBattleStageIds([1001001],[detail,detail]),/identity mismatch/);
});
