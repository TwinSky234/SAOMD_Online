import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {dayWindow,missionRows,rewardRows} from './contract.mjs';

const catalog=JSON.parse(readFileSync(new URL('./catalog.json',import.meta.url),'utf8'));
const milestones=[
 [125,30,0,2],[126,50,125,2],[127,100,126,2],[128,200,127,4],
 [129,250,128,2],[130,300,129,2],[131,350,130,2],[132,365,131,4],
 [139,150,0,4],[140,300,139,4],[141,400,140,2],[142,480,141,4],
];
const window=dayWindow(new Date('2026-11-30T15:00:00Z'));
function rows(bonusLoginDays, claimedIDs=[]){
 const claimed=claimedIDs.map(id=>({kind:'normal',period:'once',id}));
 const {normal}=missionRows(catalog,{claimed,bonusLoginDays,loginDays:500,clears:[],chapters:{},
  scouted:0,questCount:0,supporterCount:0,chatCount:0},window);
 return normal;
}

test('Assault Team unlocks the preserved login mission branches and original crystal rewards',()=>{
 for(const [id,target,prerequisite,amount] of milestones){
  const definition=catalog.normal.find(m=>m.master_mission_id===id);
  assert.deepEqual(definition,catalog.allNormalDefinitions.find(m=>m.master_mission_id===id));
  assert.equal(definition.category,1002);
  assert.equal(definition.mission_type,1);
  assert.equal(Number(definition.clear_conditions),target);
  assert.equal(definition.required_mission,prerequisite);
  assert.deepEqual(rewardRows(catalog,'normal',id).map(r=>[r.reward_type,r.reward_id,r.amount]),[[1,30006,amount]]);
  const previous=prerequisite?[prerequisite]:[];
  assert.equal(rows(target-1,previous).find(r=>r.id===id)?.status,0);
  assert.equal(rows(target,previous).find(r=>r.id===id)?.status,1);
  assert.equal(rows(target,[...previous,id]).find(r=>r.id===id)?.status,2);
  if(prerequisite)assert.equal(rows(target).some(r=>r.id===id),false);
 }
});
