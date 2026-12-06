import assert from 'node:assert/strict';
import test from 'node:test';
import {queueRankingRewards} from './ranking_event_store.mjs';

const player = '11111111-1111-4111-8111-111111111111';
const event = 423801;
const window = {id:'ranking-423801-20270106',revision:1,open:true};
const weapon = {group:32380102,content:3238010201,item:30125,points:10000};
const character = {group:32380101,content:3238010101,item:30124,points:20000};
const milestones = [weapon,character];
const sources = {
 event:'99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
 event_quest_2:'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4',
 event_quest_score:'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b',
 event_point_reward:'fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34',
};

test('the original Ruby Palace ranking queues each Crystal in the Gift Box at its own EP milestone', async () => {
 const gifts = new Map();
 let total = 9999;
 const tx = async (strings,...values) => {
  const query = strings.join('?').trim();
  if (query.startsWith('with latest as')) {
   assert.equal(values[0],event);
   return [window];
  }
  if (query.startsWith('select m.source_name, m.payload')) {
   assert.equal(values[1],String(event));
   return Object.entries({
    event:{id:event,type:3,is_ranking:1},
    event_quest_2:{quests:[{event_id:event,quest_id:4238025}]},
    event_quest_score:{quest_scores:[{event_id:event,quest_id:4238025,quest_difficulty:1,clear_score:500000}]},
    event_point_reward:{points:milestones.map(row=>({event_id:event,points:row.points,reward_group_id:row.group}))},
   }).map(([source_name,payload])=>({source_name,payload,source_sha256:sources[source_name]}));
  }
  if (query.startsWith('select enabled and status=')) return [{enabled:true,closed:false}];
  if (query.startsWith('select s.place, s.total_ep')) return [{place:7,total_ep:total}];
  if (query.startsWith('select m.payload from saomd.master_records')) {
   return milestones.filter(row=>values[1].includes(String(row.group))).map(row=>({payload:{
    group_id:row.group,contents:[{content_id:row.content,reward_type:1,reward_id:row.item,amount:10}]
   }}));
  }
  assert.match(query,/^insert into saomd.gifts/);
  assert.match(query,/on conflict\(player_id,source_key\) do nothing/);
  assert.equal(values[0],player);
  const inserted=[];
  for(const gift of values[1])if(!gifts.has(gift.source_key)){
   gifts.set(gift.source_key,gift);
   inserted.push({id:gifts.size});
  }
  return inserted;
 };
 tx.json=value=>value;

 assert.equal(await queueRankingRewards(tx,player,event),0);
 total=10000;
 assert.equal(await queueRankingRewards(tx,player,event),1);
 total=19999;
 assert.equal(await queueRankingRewards(tx,player,event),0);
 total=20000;
 assert.equal(await queueRankingRewards(tx,player,event),1);
 assert.equal(await queueRankingRewards(tx,player,event),0);
 assert.deepEqual([...gifts.values()].map(row=>[row.reward_type,row.reward_id,row.amount]),[[1,30125,10],[1,30124,10]]);
});
