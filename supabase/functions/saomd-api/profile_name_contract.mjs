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
     request.protocol!==1||request.build!==555)
    throw new Error('Invalid name request');
  const keys=Object.keys(request).sort().join(',');
  const edit=keys==='build,display_name,expected_comment,expected_name,profile_comment,protocol';
  if(!edit&&keys!=='build,display_name,expected_name,protocol')throw new Error('Invalid name request');
  /** @type {{displayName:string,expectedName:string,profileComment?:string,expectedComment?:string}} */
  const result={displayName:name(request.display_name),expectedName:name(request.expected_name)};
  if(edit) {
    result.profileComment=comment(request.profile_comment);
    result.expectedComment=comment(request.expected_comment);
  }
  return result;
}
function comment(value) {
  if(typeof value!=='string'||new TextEncoder().encode(value).length>256||/[\u0000-\u001f\u007f-\u009f\ud800-\udfff]/u.test(value))
    throw new Error('Invalid profile comment');
  return value;
}
export function profileNameDecision(current,change,currentComment=null){
  const edit=change.profileComment!==undefined;
  if(current===change.displayName&&(!edit||currentComment===change.profileComment))return 'confirmed';
  if(current===change.expectedName&&(!edit||currentComment===null||currentComment===change.expectedComment))return 'update';
  throw new Error('Player profile changed');
}
