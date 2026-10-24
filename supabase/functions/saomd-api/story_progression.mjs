/**
 * Registered main-story progression contract for original SAOMD build555.
 *
 * Main story is strictly the original SAO/ALO/GGO worlds 1001/1002/1003.
 * Event worlds (notably 9001) never participate in this ledger.
 */
'use strict';

export const STORY_WORLD_IDS=Object.freeze([1001,1002,1003]);
export const STORY_QUEST_TYPES=Object.freeze({Quest:'battle',Story:'story'});
export const MISSION_UNLOCK_QUEST_ID=1002001;

const stop=why=>{throw Error('story progression STOP: '+why);};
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

export function savedBattleStageIds(clearedIds,details=[]){
 if(!Array.isArray(details))stop('clear details missing');
 const known=new Set(clearedIds),stages=new Set(),quests=new Set();
 for(const row of details){
  const q=Number(row.quest_id);
  if(!known.has(q)||quests.has(q))stop('clear detail identity mismatch');
  quests.add(q);
  if(row.clear_kind==='story'){
   if(row.native_stage_id!==null)stop('story detail has battle stage');
   continue;
  }
  const stage=Number(row.native_stage_id);
  if(row.clear_kind!=='battle'||!positive(stage)||Math.floor(stage/100)!==q||![1,2].includes(stage%100))stop('invalid saved battle stage');
  stages.add(stage);
 }
 return Object.freeze([...stages].sort((a,b)=>a-b));
}

export function computeStoryProgress(rows,clearedIds=[],clearDetails=[]){
 const normalized=normalizeAppearanceRows(rows);
 const cleared=normalizeClearedIds(clearedIds,normalized.questIds);

 // Every stored clear must itself be reachable through at least one original
 // non-self prerequisite edge. This prevents fabricated later-story snapshots.
 for(const id of cleared){
  const own=normalized.rows.filter(x=>x.questId===id);
  if(!own.some(x=>x.requiredClearedQuest===0||
      (x.requiredClearedQuest!==id&&cleared.has(x.requiredClearedQuest))))
   stop('cleared quest violates prerequisite graph');
 }

 const unlockedStages=normalized.rows.filter(x=>
  x.requiredClearedQuest===0||cleared.has(x.requiredClearedQuest));
 const unlockedQuestIds=[...new Set(unlockedStages.map(x=>x.questId))].sort((a,b)=>a-b);
 const lockedQuestIds=[...normalized.questIds]
  .filter(x=>!unlockedQuestIds.includes(x)).sort((a,b)=>a-b);
 return Object.freeze({
  version:1,
  scope:'registered-main-story-progress',
  build:555,
  complete:true,
  worldIds:STORY_WORLD_IDS,
  prerequisiteSource:'quest_appearance.required_cleared_quest',
  clearedQuestIds:Object.freeze([...cleared].sort((a,b)=>a-b)),
  unlockedQuestIds:Object.freeze(unlockedQuestIds),
  lockedQuestIds:Object.freeze(lockedQuestIds),
  unlockedStageIds:Object.freeze(unlockedStages.map(x=>x.stageId).sort((a,b)=>a-b)),
  clearedBattleStageIds:savedBattleStageIds([...cleared],clearDetails),
  missionUnlockQuestId:MISSION_UNLOCK_QUEST_ID,
  missionUnlocked:cleared.has(MISSION_UNLOCK_QUEST_ID)
 });
}

export function validateStoryClearRequest(value){
 if(value===null||typeof value!=='object'||Array.isArray(value))
  stop('request object required');
 const keys=Object.keys(value);
 if(keys.some(k=>!['quest_id','native_stage_id','clear_kind','request_key'].includes(k)))
  stop('unknown request field');
 const questId=Number(value.quest_id);
 const nativeStageRaw=value.native_stage_id;
 const nativeStageId=nativeStageRaw===null||nativeStageRaw===undefined?
  null:Number(nativeStageRaw);
 const kind=value.clear_kind;
 const requestKey=value.request_key;
 if(!positive(questId)||
    (nativeStageId!==null&&!positive(nativeStageId))||
    (kind!=='battle'&&kind!=='story')||
    typeof requestKey!=='string'||
    !/^story_[A-Za-z0-9_-]{20,90}$/.test(requestKey))
  stop('invalid clear request');
 if(kind==='battle'&&nativeStageId===null)
  stop('battle clear requires native stage');
 if(kind==='story'&&nativeStageId!==null)
  stop('story clear must not include native stage');
 return Object.freeze({questId,nativeStageId,clearKind:kind,requestKey});
}

export function firstUnlockAppearance(rows,questId){
 const normalized=normalizeAppearanceRows(rows);
 const own=normalized.rows.filter(x=>x.questId===Number(questId));
 if(!own.length)stop('quest absent from original appearance master');
 const nonSelf=own.filter(x=>x.requiredClearedQuest!==x.questId);
 if(nonSelf.length!==1)
  stop('quest must have exactly one first-unlock appearance row');
 return nonSelf[0];
}

export function validateStoryMasterRequest(questMaster,request){
 const req=validateStoryClearRequest(request);
 if(!questMaster||typeof questMaster!=='object'||Array.isArray(questMaster))
  stop('quest master required');
 const masterId=Number(questMaster.id);
 const worldId=Number(questMaster.world_id);
 const type=questMaster.type;
 if(masterId!==req.questId||!STORY_WORLD_IDS.includes(worldId))
  stop('quest is not in registered main story');
 const expectedKind=STORY_QUEST_TYPES[type];
 if(!expectedKind||expectedKind!==req.clearKind)
  stop('clear kind does not match original quest type');

 if(req.clearKind==='battle'){
  // Observed original build555 runtime stage identity is quest_id*100+difficulty.
  // Require BOTH the quest prefix and an original quest_level difficulty.
  if(Math.floor(req.nativeStageId/100)!==req.questId)
   stop('native battle stage does not belong to quest');
  const allowed=questMaster.allowed_difficulties;
  if(!Array.isArray(allowed)||allowed.length<1||
     allowed.some(x=>!Number.isSafeInteger(Number(x))||Number(x)<1)||
     new Set(allowed.map(Number)).size!==allowed.length)
   stop('original battle difficulties missing');
  const difficulty=req.nativeStageId%100;
  if(!allowed.map(Number).includes(difficulty))
   stop('native battle difficulty is not in original quest_level');
 }
 return Object.freeze({
  request:req,questType:type,worldId,
  allowedDifficulties:req.clearKind==='battle'?
   Object.freeze(questMaster.allowed_difficulties.map(Number).sort((a,b)=>a-b)):
   Object.freeze([])
 });
}

export function validateMainStoryClear(rows,clearedIds,questMaster,request){
 const master=validateStoryMasterRequest(questMaster,request);
 const req=master.request;
 const progress=computeStoryProgress(rows,clearedIds);
 if(!progress.unlockedQuestIds.includes(req.questId))
  stop('quest is still locked');
 const appearance=firstUnlockAppearance(rows,req.questId);

 return Object.freeze({
  request:req,
  progressBefore:progress,
  appearance,
  canonicalStageId:appearance.stageId,
  questType:master.questType,
  worldId:master.worldId,
  allowedDifficulties:master.allowedDifficulties
 });
}
