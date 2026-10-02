import test from 'node:test';
import assert from 'node:assert/strict';
import {
 INITIAL_STORY_QUEST_ID,MISSION_UNLOCK_QUEST_ID,
 storyProgressionFromRows,canClearStage
} from '../client/p434_story_progression_contract.mjs';

// Exact early build-555 quest_appearance relationships recovered from the
// imported original master. f002=1 rows are the first stage/difficulty path.
const rows=[
 {quest_id:1001001,stage_id:10010011,required_cleared_quest:0},
 {quest_id:1001001,stage_id:10010012,required_cleared_quest:1001001},
 {quest_id:1002001,stage_id:10020011,required_cleared_quest:1001001},
 {quest_id:1002001,stage_id:10020012,required_cleared_quest:1002001},
 {quest_id:1002002,stage_id:10020021,required_cleared_quest:1002001},
 {quest_id:1002002,stage_id:10020022,required_cleared_quest:1002002},
 {quest_id:1002003,stage_id:10020031,required_cleared_quest:1002002}
];

test('fresh player exposes only the original initial Quest 1-1 path',()=>{
 const p=storyProgressionFromRows(rows,[]);
 assert.equal(INITIAL_STORY_QUEST_ID,1001001);
 assert.deepEqual(p.unlockedQuestIds,[1001001]);
 assert.deepEqual(p.unlockedStageIds,[10010011]);
 assert.equal(p.missionUnlocked,false);
 assert.equal(canClearStage(rows,[],10020011),false);
});

test('clearing Quest 1-1 opens Quest 2-1 but keeps Mission locked',()=>{
 const p=storyProgressionFromRows(rows,[1001001]);
 assert.deepEqual(p.unlockedQuestIds,[1001001,1002001]);
 assert.deepEqual(p.unlockedStageIds,[10010011,10010012,10020011]);
 assert.equal(p.missionUnlocked,false);
 assert.equal(canClearStage(rows,[1001001],10020011),true);
 assert.equal(canClearStage(rows,[1001001],10020021),false);
});

test('clearing exact Quest 2-1 opens next story node and Mission',()=>{
 const p=storyProgressionFromRows(rows,[1001001,1002001]);
 assert.equal(MISSION_UNLOCK_QUEST_ID,1002001);
 assert.equal(p.missionUnlocked,true);
 assert.deepEqual(p.unlockedQuestIds,[1001001,1002001,1002002]);
 assert.equal(canClearStage(rows,[1001001,1002001],10020021),true);
 assert.equal(canClearStage(rows,[1001001,1002001],10020031),false);
});

test('cannot skip progression by claiming a locked later stage',()=>{
 assert.equal(canClearStage(rows,[],10020031),false);
 assert.equal(canClearStage(rows,[1001001],10020031),false);
 assert.throws(()=>storyProgressionFromRows(rows,[1002003]),/P4\.34 story progression STOP/);
});

test('contract rejects duplicate stages and duplicate clear identities',()=>{
 assert.throws(()=>storyProgressionFromRows([...rows,rows[0]],[]),/duplicate stage id/);
 assert.throws(()=>storyProgressionFromRows(rows,[1001001,1001001]),/duplicate cleared quest/);
});
