// Private reconstruction transport limits, not a claim about historical server
// naming rules. The original native input widget retains its own restrictions.
function name(value) {
  if(typeof value!=='string'||!value.trim()||new TextEncoder().encode(value).length>128||/[\u0000-\u001f\u007f-\u009f]/u.test(value))
    throw new Error('Invalid display name');
  for(const character of value){const n=character.codePointAt(0);if(n>=0xd800&&n<=0xdfff)throw new Error('Invalid Unicode');}
  return value;
}
export function validateProfileName(request){
  if(!request||Array.isArray(request)||typeof request!=='object'||
     Object.keys(request).sort().join(',')!=='build,display_name,expected_name,protocol'||request.protocol!==1||request.build!==555)
    throw new Error('Invalid name request');
  return {displayName:name(request.display_name),expectedName:name(request.expected_name)};
}
export function profileNameDecision(current,change){
  if(current===change.displayName)return 'confirmed';
  if(current===change.expectedName)return 'update';
  throw new Error('Display name changed; preserve current profile');
}
