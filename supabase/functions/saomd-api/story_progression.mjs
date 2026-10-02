/**
 * P4.34 server-side story progression helpers.
 * Source-only until the original Android quest-clear callback is identified.
 */
'use strict';

export const P434_MISSION_UNLOCK_QUEST_ID=1002001;

const stop=why=>{throw Error('P4.34 story server STOP: '+why);};
const positive=n=>Number.isSafeInteger(n)&&n>0&&n<=Number.MAX_SAFE_INTEGER;

export function normalizeAppearanceRows(rows){
 if(!Array.isArray(rows)||rows.length<1)stop('appearance rows missing');
 const stageIds=new Set(),questIds=new Set(),out=[];
 for(const raw of rows){
  if(raw===null||typeof raw!=='object'||Array.isArray(raw))
   stop('invalid appearance row');
  const questId=Number(raw.quest_id);
  const stageId=Number(raw.stage_id);
  const required=Number(raw.required_cleared_quest);
  if(!positive(questId)||!positive(stageId)||!Number.isSafeInteger(required)||required<0)
   stop('invalid quest/stage prerequisite');
  if(stageIds.has(stageId))stop('duplicate stage');
  stageIds.add(stageId);questIds.add(questId);
  out.push(Object.freeze({questId,stageId,requiredClearedQuest:required}));
 }
 return Object.freeze({rows:Object.freeze(out),questIds});
}

export function normalizeClearedIds(ids,knownQuestIds){
 if(!Array.isArray(ids))stop('cleared ids missing');
 const out=new Set();
 for(const value of ids){
  const id=Number(value);
  if(!positive(id)||out.has(id))stop('invalid or duplicate cleared quest');
  if(knownQuestIds&&!knownQuestIds.has(id))stop('unknown cleared quest');
  out.add(id);
 }
 return out;
}

export function computeStoryProgress(rows,clearedIds=[]){
 const normalized=normalizeAppearanceRows(rows);
 const cleared=normalizeClearedIds(clearedIds,normalized.questIds);
 for(const id of cleared){
  const own=normalized.rows.filter(x=>x.questId===id);
  if(!own.some(x=>x.requiredClearedQuest===0||
      (x.requiredClearedQuest!==id&&cleared.has(x.requiredClearedQuest))))
   stop('cleared quest violates prerequisite graph');
 }
 const unlockedStages=normalized.rows.filter(x=>
  x.requiredClearedQuest===0||cleared.has(x.requiredClearedQuest));
 const unlockedQuestIds=[...new Set(unlockedStages.map(x=>x.questId))].sort((a,b)=>a-b);
 const lockedQuestIds=[...normalized.questIds].filter(x=>!unlockedQuestIds.includes(x)).sort((a,b)=>a-b);
 return Object.freeze({
  scope:'registered-story-progress-v1',
  build:555,
  complete:true,
  prerequisiteSource:'quest_appearance.required_cleared_quest',
  clearedQuestIds:Object.freeze([...cleared].sort((a,b)=>a-b)),
  unlockedQuestIds:Object.freeze(unlockedQuestIds),
  lockedQuestIds:Object.freeze(lockedQuestIds),
  unlockedStageIds:Object.freeze(unlockedStages.map(x=>x.stageId).sort((a,b)=>a-b)),
  missionUnlockQuestId:P434_MISSION_UNLOCK_QUEST_ID,
  missionUnlocked:cleared.has(P434_MISSION_UNLOCK_QUEST_ID)
 });
}

export function validateStoryClearRequest(value){
 if(value===null||typeof value!=='object'||Array.isArray(value))
  stop('request object required');
 const keys=Object.keys(value);
 if(keys.some(k=>!['quest_id','stage_id','request_key'].includes(k)))
  stop('unknown request field');
 const questId=Number(value.quest_id),stageId=Number(value.stage_id);
 const requestKey=value.request_key;
 if(!positive(questId)||!positive(stageId)||
    typeof requestKey!=='string'||!/^quest_[A-Za-z0-9_-]{16,80}$/.test(requestKey))
  stop('invalid clear request');
 return Object.freeze({questId,stageId,requestKey});
}

export function validateFirstClearAgainstAppearance(rows,clearedIds,request){
 const req=validateStoryClearRequest(request);
 const progress=computeStoryProgress(rows,clearedIds);
 const match=normalizeAppearanceRows(rows).rows.find(x=>
  x.questId===req.questId&&x.stageId===req.stageId);
 if(!match)stop('quest stage absent from original appearance master');
 if(!progress.unlockedStageIds.includes(req.stageId))
  stop('quest stage is still locked');
 if(match.requiredClearedQuest===req.questId)
  stop('self-prerequisite stage cannot establish first clear');
 return Object.freeze({request:req,progressBefore:progress,appearance:match});
}
