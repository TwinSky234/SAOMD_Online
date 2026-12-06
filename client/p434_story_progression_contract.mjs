/**
 * P4.34 story/quest progression contract.
 *
 * IMPORTANT: this does not invent a linear quest order. The original build-555
 * quest_appearance master already gives each stage's prerequisite in
 * required_cleared_quest. A stage is available only when that prerequisite is
 * zero or the referenced quest has genuinely been cleared by this player.
 *
 * Device evidence from P4.33: the original Mission lock dialog says
 * "[Unlock_Feature #2] Complete quest 2-1." The imported original quest master
 * maps Quest 2-1 to quest_id 1002001 ("To Tolbana"). Mission therefore remains
 * locked until that exact quest is in the authenticated cleared set.
 */
'use strict';

export const INITIAL_STORY_QUEST_ID=1001001;
export const MISSION_UNLOCK_QUEST_ID=1002001;

const bad=why=>{throw Error('P4.34 story progression STOP: '+why);};
const positive=n=>Number.isSafeInteger(n)&&n>0&&n<=0xffffffff;
const prerequisite=n=>Number.isSafeInteger(n)&&n>=0&&n<=0xffffffff;

export function normalizeQuestAppearanceRows(rows){
 if(!Array.isArray(rows)||rows.length<1)bad('quest appearance rows missing');
 const stages=new Set(),out=[];
 for(const raw of rows){
  if(raw===null||typeof raw!=='object'||Array.isArray(raw))
   bad('invalid quest appearance row');
  const questId=Number(raw.quest_id);
  const stageId=Number(raw.stage_id);
  const required=Number(raw.required_cleared_quest);
  if(!positive(questId)||!positive(stageId)||!prerequisite(required))
   bad('invalid quest/stage/prerequisite identity');
  if(stages.has(stageId))bad('duplicate stage id');
  stages.add(stageId);
  out.push(Object.freeze({questId,stageId,requiredClearedQuest:required}));
 }
 return Object.freeze(out.sort((a,b)=>a.stageId-b.stageId));
}

export function storyProgressionFromRows(rows,clearedQuestIds=[]){
 const appearance=normalizeQuestAppearanceRows(rows);
 if(!Array.isArray(clearedQuestIds))bad('cleared quest list missing');
 const questIds=new Set(appearance.map(x=>x.questId));
 const cleared=new Set();
 for(const value of clearedQuestIds){
  const id=Number(value);
  if(!positive(id)||cleared.has(id))bad('invalid or duplicate cleared quest');
  if(!questIds.has(id))bad('cleared quest absent from supplied appearance scope');
  cleared.add(id);
 }
 // A persisted cleared set must itself be reachable from the original
 // prerequisite graph. A self-prerequisite is a replay/difficulty unlock, not
 // permission to claim a quest as initially cleared.
 for(const id of cleared){
  const own=appearance.filter(x=>x.questId===id);
  const reachable=own.some(x=>x.requiredClearedQuest===0||
   (x.requiredClearedQuest!==id&&cleared.has(x.requiredClearedQuest)));
  if(!reachable)bad('cleared quest violates original prerequisite graph');
 }
 const unlockedStages=appearance.filter(x=>
  x.requiredClearedQuest===0||cleared.has(x.requiredClearedQuest));
 const unlockedQuestIds=[...new Set(unlockedStages.map(x=>x.questId))].sort((a,b)=>a-b);
 const lockedQuestIds=[...questIds].filter(id=>!unlockedQuestIds.includes(id)).sort((a,b)=>a-b);
 return Object.freeze({
  scope:'p434-original-quest-appearance-progression',
  build:555,
  prerequisiteSource:'quest_appearance.required_cleared_quest',
  clearedQuestIds:Object.freeze([...cleared].sort((a,b)=>a-b)),
  unlockedQuestIds:Object.freeze(unlockedQuestIds),
  lockedQuestIds:Object.freeze(lockedQuestIds),
  unlockedStageIds:Object.freeze(unlockedStages.map(x=>x.stageId).sort((a,b)=>a-b)),
  missionUnlockQuestId:MISSION_UNLOCK_QUEST_ID,
  missionUnlocked:cleared.has(MISSION_UNLOCK_QUEST_ID),
  nativeSaveModified:false,
  backendWritten:false
 });
}

export function canClearStage(rows,clearedQuestIds,stageId){
 if(!positive(Number(stageId)))bad('invalid stage id');
 const progress=storyProgressionFromRows(rows,clearedQuestIds);
 return progress.unlockedStageIds.includes(Number(stageId));
}
