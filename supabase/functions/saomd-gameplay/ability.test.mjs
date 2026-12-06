import test from 'node:test';import assert from 'node:assert/strict';import {readFileSync} from 'node:fs';
import {planAbility} from './ability.mjs';import {validateRequest} from './contract.mjs';
const f=JSON.parse(readFileSync(new URL('../../../ios/tests/fixtures/skill-masters.json',import.meta.url)));
function fixture(master=35001,level=1){const character=f.characters.find(c=>c.id===master),board=f.boards.find(b=>b.ability_board_id===character.ability_board_id);
 const masters={character,board,values:f.values.find(c=>c.character_id===master),costs:f.costs};
 const items=[...new Set(f.costs.flatMap(c=>c.items.filter(i=>i.item_id>0).map(i=>i.item_id)))].sort((a,b)=>a-b).map(master_item_id=>({master_item_id,amount:9999}));
 const request={version:1,request_key:'00000000-0000-4000-8000-000000000002',operation:'ability',selection:{character_id:1,node_ids:[]},before:{native_owner:'100000838',formation_digest:'a'.repeat(64),gold:1199,diamond:12,capacity:200,characters:[{id:1,master_character_id:master,level,exp:0,max_exp:0,limit_break:0}],items,equipment:[{id:7,master_equipment_id:1100021,level:1,favorite:true}],assignments:[{character_id:1,equipment:[7,0,0]}],attributes:[{id:1,active:[0,0,0],passive:[0,0,0],values:Array(10).fill(0)}]}};
 return {request,masters};}
function path(board,node){const nodes=[];while(node?.parent_node_id){nodes.push(node.local_node_id);node=board.nodes.find(n=>n.local_node_id===node.parent_node_id);}return nodes.reverse();}
test('baseline repairs missing SS1 without charging or changing formation, levels or gear',()=>{
 const {request,masters}=fixture(),r=planAbility(request,masters,null);assert.deepEqual(r.after.attributes[0].active,[1,1,1]);
 const expected=structuredClone(request.before);expected.attributes[0].active=[1,1,1];assert.deepEqual(r.after,expected);assert.equal(r.awards.nodes.length,1);assert.equal(r.awards.items.length,0);
 assert.equal(r.native.active_skill.length,3);assert(r.native.active_skill.every(s=>s.level===1));assert.deepEqual(r.native.total_value.ability_attack,0);
});
test('recovered skill branch enforces level 10 for rank 2 and level 50 for SS3 rank 4',()=>{
 for(const [level,rank]of [[10,2],[40,3],[50,4],[70,5]]){const {request,masters}=fixture(35001,level),target=masters.board.nodes.find(n=>n.type===11&&n.required_level===level);
  request.selection.node_ids=[...new Set(masters.board.nodes.filter(n=>n.type===11&&n.required_level<=level).flatMap(n=>path(masters.board,n)))];const r=planAbility(request,masters,null);assert.deepEqual(r.after.attributes[0].active,[rank,rank,rank]);
  request.before.characters[0].level=level-1;assert.throws(()=>planAbility(request,masters,null),/level too low/);
 }
});
test('Battle Skill nodes activate their original individual passive slot',()=>{
 const {request,masters}=fixture(35001,20),target=masters.board.nodes.find(n=>n.type===12&&n.required_level===20);request.selection.node_ids=path(masters.board,target);
 assert.deepEqual(planAbility(request,masters,null).after.attributes[0].passive,[1,0,0]);
});
test('unlock consumes exact recovered crystals once and a duplicate released node is rejected',()=>{
 const {request,masters}=fixture(35001,10),node=masters.board.nodes.find(n=>n.type===1&&n.required_level===1);request.selection.node_ids=[node.local_node_id];
 const r=planAbility(request,masters,null),cost=masters.costs.find(n=>n.node_id===node.node_id);for(const item of cost.items)if(item.amount>0)assert.equal(r.after.items.find(n=>n.master_item_id===item.item_id).amount,9999-item.amount);
 assert.equal(r.after.attributes[0].values[0],masters.values.nodes.find(n=>n.node_id===node.node_id).value);
 request.before=r.after;assert.throws(()=>planAbility(request,masters,{nodes:r.awards.nodes}),/already unlocked/);
});
test('missing parents, insufficient materials and unrecovered limit-break nodes fail without mutation',()=>{
 const {request,masters}=fixture(35001,50);request.selection.node_ids=[masters.board.nodes.find(n=>n.type===11&&n.required_level===50).local_node_id];assert.throws(()=>planAbility(request,masters,null),/Parent ability/);
 request.selection.node_ids=[masters.board.nodes.find(n=>n.type===1&&n.required_level===1).local_node_id];request.before.items=[];const before=structuredClone(request);assert.throws(()=>planAbility(request,masters,null),/Not enough/);assert.deepEqual(request,before);
 request.selection.node_ids=[masters.board.nodes.find(n=>n.type===9).local_node_id];assert.throws(()=>planAbility(request,masters,null),/Limit-break/);
});
test('baseline preserves earned skills and rejects malformed or unowned selections',()=>{
 const {request,masters}=fixture(11001,3);request.before.attributes[0].active=[4,4,4];request.before.attributes[0].values[6]=10;assert.deepEqual(planAbility(request,masters,null).after,request.before);
 request.selection.character_id=99;assert.throws(()=>validateRequest(request));request.selection.character_id=1;request.selection.node_ids=[149,149];assert.throws(()=>validateRequest(request));
});

test('concurrent ability retries consume once, committed responses recover, cancelled keys cannot spend',async()=>{
 const {settleGameplay,cancelStrengthen}=await import('./settlement.mjs');const {request,masters}=fixture(35001,10);request.selection.node_ids=path(masters.board,masters.board.nodes.find(n=>n.type===11&&n.required_level===10));
 const owner='00000000-0000-4000-8000-000000000001';let state={value:structuredClone(request.before),receipt:null,commits:0},tail=Promise.resolve();
 const store={transaction:async f=>{let release;const next=new Promise(r=>release=r),prior=tail;tail=next;await prior;try{return await f({
  lockPlayer:async()=>({registered:true,native_owner:request.before.native_owner}),receipt:async()=>state.receipt,pending:async()=>false,
  verifyAndSeed:async(p,b)=>assert.deepEqual(b,state.value),abilityMasters:async()=>({masters,state:null}),
  saveState:async(p,r)=>{state.value=structuredClone(r.after);++state.commits;},insertReceipt:async(p,r)=>state.receipt=r,
  insertCancellation:async(p,r)=>state.receipt=r
 });}finally{release();}}};
 const result=await Promise.all(Array.from({length:6},()=>settleGameplay(store,owner,request)));assert.equal(state.commits,1);assert.equal(result.filter(r=>!r.replayed).length,1);
 assert.equal((await cancelStrengthen(store,owner,request)).cancelled,false);assert.equal(state.commits,1);
 state={value:structuredClone(request.before),receipt:null,commits:0};assert.equal((await cancelStrengthen(store,owner,request)).cancelled,true);
 assert.equal((await settleGameplay(store,owner,request)).scope,'registered-gameplay-cancelled');assert.equal(state.commits,0);assert.deepEqual(state.value,request.before);
});
