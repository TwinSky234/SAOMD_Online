function requireValue(ok,message){if(!ok)throw new Error(message);}
function integer(n,low,high){return Number.isSafeInteger(n)&&n>=low&&n<=high;}

export function normalRules(rules){
  requireValue(rules&&typeof rules==='object'&&!Array.isArray(rules),'Quoted Scout rules object required');
  requireValue(integer(rules.revision,1,2147483647),'Invalid quoted Scout rules revision');
  requireValue(['historical_verified','personal_standard_fallback'].includes(rules.provenance),'Unsupported quoted Scout provenance');
  requireValue(Array.isArray(rules.sources)&&rules.sources.length>0&&rules.sources.every(s=>typeof s==='string'&&s.length>0),'Quoted Scout rule sources required');
  requireValue(Array.isArray(rules.options)&&rules.options.length>0&&rules.options.length<=3,'Quoted Scout draw options required');
  const seen=new Set();
  const options=rules.options.map(option=>{
    requireValue(option&&typeof option==='object'&&!Array.isArray(option),'Invalid quoted Scout draw option');
    requireValue(integer(option.count,1,11)&&[1,10,11].includes(option.count)&&!seen.has(option.count),'Invalid or duplicate quoted Scout draw count');
    requireValue(integer(option.cost,0,2147483647),'Explicit quoted Scout total cost required');
    seen.add(option.count);
    return {count:option.count,cost:option.cost};
  });
  return {revision:rules.revision,provenance:rules.provenance,sources:[...rules.sources],options};
}

export function normalPlan(rules,count){
  const parsed=normalRules(rules);
  requireValue(integer(count,1,11)&&[1,10,11].includes(count),'Invalid quoted Scout draw count');
  const option=parsed.options.find(o=>o.count===count);
  requireValue(option,'Quoted Scout draw count is not configured');
  return {...option,revision:parsed.revision};
}
