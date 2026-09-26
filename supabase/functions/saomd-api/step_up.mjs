// Explicit, versioned step rules. Artwork is never treated as a complete rate table.
function requireValue(ok, message) { if (!ok) throw new Error(message); }
function integer(n, low, high) { return Number.isSafeInteger(n) && n >= low && n <= high; }

export function sideOptions(rules) {
  requireValue(rules && typeof rules === 'object' && integer(rules.revision, 1, 2147483647), 'Invalid rules revision');
  const raw = rules.side_options ?? [];
  requireValue(Array.isArray(raw) && raw.length <= 3, 'Invalid side option list');
  const seen = new Set();
  return raw.map(option => {
    requireValue(option && typeof option === 'object' && !Array.isArray(option), 'Invalid side option');
    requireValue(integer(option.count, 1, 11) && [1,10,11].includes(option.count) && !seen.has(option.count), 'Invalid or duplicate side count');
    requireValue(integer(option.cost, 0, 2147483647), 'Explicit side option cost required');
    seen.add(option.count);
    return {count:option.count,cost:option.cost};
  });
}

export function stepPlan(rules, completed, basePool) {
  requireValue(rules && typeof rules === 'object' && integer(rules.revision, 1, 2147483647), 'Invalid rules revision');
  requireValue(integer(completed, 0, 2147483646), 'Invalid completed count');
  requireValue(Array.isArray(rules.steps) && rules.steps.length > 0 && rules.steps.length <= 100, 'Invalid step list');
  requireValue(rules.repeat_from === null || integer(rules.repeat_from, 1, rules.steps.length), 'Explicit repeat_from required');
  requireValue(['personal', 'historical_verified', 'personal_standard_fallback'].includes(rules.provenance), 'Explicit provenance required');
  requireValue(Array.isArray(rules.sources) && rules.sources.length > 0 && rules.sources.every(s => typeof s === 'string' && s.length > 0), 'Rule sources required');
  const sides=sideOptions(rules);
  const base = new Map(basePool.map(r => [String(r.character_id), r]));
  requireValue(base.size === basePool.length && base.size > 0, 'Invalid base pool');
  const plans = rules.steps.map((s, i) => {
    requireValue(integer(s.cost, 0, 2147483647) && [1, 10, 11].includes(s.count), 'Explicit cost and count required');
    requireValue(s.weights && typeof s.weights === 'object' && !Array.isArray(s.weights), 'Explicit step weights required');
    const pool = Object.entries(s.weights).map(([id, weight]) => {
      requireValue(base.has(id) && integer(weight, 1, 2147483647), 'Invalid step pool member or weight');
      return {...base.get(id), weight};
    });
    requireValue(pool.length > 0 && Number.isSafeInteger(pool.reduce((n,r)=>n+r.weight,0)), 'Invalid step pool total');
    const guarantee = s.guarantee;
    requireValue(guarantee === null || (guarantee && integer(guarantee.count, 1, s.count) && Array.isArray(guarantee.ids) && guarantee.ids.length > 0), 'Explicit guarantee required');
    let guaranteed = [];
    if (guarantee !== null) {
      const ids = new Set(guarantee.ids.map(String));
      requireValue(ids.size === guarantee.ids.length && [...ids].every(id => pool.some(r => String(r.character_id) === id)), 'Guarantee must be a unique subset of the step pool');
      guaranteed = pool.filter(r => ids.has(String(r.character_id)));
    }
    return {step: i+1, cost: s.cost, count: s.count, pool, guaranteed,
      guaranteed_count: guarantee?.count ?? 0, side_options:sides};
  });
  let index = completed;
  if (index >= plans.length) {
    if (rules.repeat_from === null) return null;
    index = rules.repeat_from-1 + (completed-plans.length) % (plans.length-rules.repeat_from+1);
  }
  return {...plans[index], revision: rules.revision, sequence: completed+1};
}
export function slotPool(plan, index) {
  requireValue(integer(index, 0, plan.count-1), 'Invalid draw slot');
  return index >= plan.count-plan.guaranteed_count ? plan.guaranteed : plan.pool;
}
export function quote(plan) {
  if (plan === null) return {available:false, completed:true, side_options:[]};
  const rates = rows => { const total=rows.reduce((n,r)=>n+r.weight,0); return rows.map(r=>({character_id:r.character_id, weight:r.weight, probability:r.weight/total})); };
  return {available:true, revision:plan.revision, sequence:plan.sequence, step:plan.step,
    cost:plan.cost, count:plan.count, guaranteed_count:plan.guaranteed_count,
    side_options:plan.side_options??[],
    normal_rates:rates(plan.pool), guaranteed_rates:rates(plan.guaranteed)};
}
