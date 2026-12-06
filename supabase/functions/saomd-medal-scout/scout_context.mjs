export const firstEventScoutBuild = 61099;
export const firstRecordCrystalCatalogBuild = 61108;
export const medalRequestKey = /^medal_[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/;

export function validScoutEvent(event) {
 return Number.isSafeInteger(event)&&event>=1&&event<=4294967295;
}

export function scoutRequestContext(params,legacyReceipt=false) {
 const buildText=params.get('build');
 const build=Number(buildText);
 if(!buildText||!/^\d{1,8}$/.test(buildText)||build<1)return null;
 if(legacyReceipt){
  const requestKey=params.get('request_key');
  if(build<firstEventScoutBuild||params.size!==2||!requestKey||!medalRequestKey.test(requestKey))return null;
  return {build,buildText,eventID:null,requestKey};
 }
 if(build<firstEventScoutBuild)return params.size===1?{build,buildText,eventID:null}:null;
 const eventText=params.get('event_id');
 const eventID=Number(eventText);
 if(params.size!==2||!eventText||!/^\d{1,10}$/.test(eventText)||!validScoutEvent(eventID))return null;
 return {build,buildText,eventID};
}

export function recordCrystalCatalogRequestContext(params) {
 const buildText=params.get('build');
 const build=Number(buildText);
 return params.size===1&&/^[1-9]\d{0,7}$/.test(buildText??'')&&build>=firstRecordCrystalCatalogBuild?
  {build,buildText,eventID:null}:null;
}
