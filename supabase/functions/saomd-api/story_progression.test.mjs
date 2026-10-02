import test from 'node:test';
import assert from 'node:assert/strict';
import {
 P434_MISSION_UNLOCK_QUEST_ID,
 computeStoryProgress,
 validateStoryClearRequest,
 validateFirstClearAgainstAppearance
} from './story_progression.mjs';

const rows=[
 {quest_id:1001001,stage_id:10010011,required_cleared_quest:0},
 {quest_id:1001001,stage_id:10010012,required_cleared_quest:1001001},
 {quest_id:1002001,stage_id:10020011,required_cleared_quest:1001001},
 {quest_id:1002001,stage_id:10020012,required_cleared_quest:1002001},
 {quest_id:1002002,stage_id:10020021,required_cleared_quest:1002001},
 {quest_id:1002003,stage_id:10020031,required_cleared_quest:1002002}
];

test('fresh registered story state starts with Quest 1-1 only',()=>{
 const p=computeStoryProgress(rows,[]);
 assert.deepEqual(p.unlockedQuestIds,[1001001]);
 assert.deepEqual(p.unlockedStageIds,[10010011]);
 assert.equal(p.missionUnlocked,false);
});

test('Quest 1-1 clear opens Quest 2-1 while Mission stays locked',()=>{
 const p=computeStoryProgress(rows,[1001001]);
 assert.deepEqual(p.unlockedQuestIds,[1001001,1002001]);
 assert.equal(p.missionUnlocked,false);
});

test('Quest 2-1 clear unlocks next story node and Mission',()=>{
 const p=computeStoryProgress(rows,[1001001,1002001]);
 assert.equal(P434_MISSION_UNLOCK_QUEST_ID,1002001);
 assert.equal(p.missionUnlocked,true);
 assert.deepEqual(p.unlockedQuestIds,[1001001,1002001,1002002]);
});

test('first clear accepts only a currently unlocked original stage',()=>{
 const req={quest_id:1002001,stage_id:10020011,request_key:'quest_ABCDEFGHIJKLMNOP'};
 const result=validateFirstClearAgainstAppearance(rows,[1001001],req);
 assert.equal(result.request.questId,1002001);
 assert.equal(result.appearance.requiredClearedQuest,1001001);
 assert.throws(()=>validateFirstClearAgainstAppearance(rows,[],req),/still locked/);
});

test('self prerequisite cannot fabricate the first clear',()=>{
 const req={quest_id:1002001,stage_id:10020012,request_key:'quest_QRSTUVWXYZabcdef'};
 assert.throws(()=>validateFirstClearAgainstAppearance(rows,[1001001],req),
  /still locked/);
 assert.throws(()=>validateFirstClearAgainstAppearance(rows,[1001001,1002001],req),
  /self-prerequisite/);
});

test('clear request is strict and fail closed',()=>{
 assert.deepEqual(validateStoryClearRequest({
  quest_id:1001001,stage_id:10010011,request_key:'quest_1234567890abcdef'
 }),{questId:1001001,stageId:10010011,requestKey:'quest_1234567890abcdef'});
 assert.throws(()=>validateStoryClearRequest({
  quest_id:1001001,stage_id:10010011,request_key:'bad'
 }),/invalid clear request/);
 assert.throws(()=>validateStoryClearRequest({
  quest_id:1001001,stage_id:10010011,request_key:'quest_1234567890abcdef',force:true
 }),/unknown request field/);
});
