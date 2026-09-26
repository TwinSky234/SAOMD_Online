import {test} from 'node:test';
import assert from 'node:assert/strict';
import {normalPlan,normalRules} from '../supabase/functions/saomd-api/historical_rules.mjs';

const rules=()=>({
  revision:3,
  provenance:'historical_verified',
  sources:['verified fixture'],
  options:[{count:1,cost:25},{count:11,cost:200}]
});

test('historical normal rules preserve exact total prices',()=>{
  const parsed=normalRules(rules());
  assert.deepEqual(parsed.options,[{count:1,cost:25},{count:11,cost:200}]);
  assert.deepEqual(normalPlan(rules(),11),{count:11,cost:200,revision:3});
});

test('historical rules reject inferred, duplicate, unverified or unsourced options',()=>{
  const mutations=[
    r=>delete r.revision,
    r=>r.provenance='personal',
    r=>r.sources=[],
    r=>r.options=[{count:11}],
    r=>r.options=[{count:1,cost:25},{count:1,cost:25}],
    r=>r.options=[{count:2,cost:50}]
  ];
  for(const mutate of mutations){
    const value=rules();mutate(value);assert.throws(()=>normalRules(value));
  }
  assert.throws(()=>normalPlan(rules(),10));
});
