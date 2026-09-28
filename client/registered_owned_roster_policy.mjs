/* Build-555 registered-account ownership preview. Pure data only.
 * Does NOT change GameApi, local save, wallet, Town, Scout, or native memory.
 * Local DummyDriver objects are mapping candidates, NEVER ownership evidence.
 */
'use strict';
const bad=(s)=>{throw new Error(s);};
const validInt=(n,label,min,max)=>
  Number.isSafeInteger(n)&&n>=min&&n<=max ? n:bad('Invalid '+label);
const validUUID=(x)=>
  typeof x==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(x);
const isRecord=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);

export function previewRegisteredOwnedRoster(server, local, {playerId,playerCode}={}) {
  if(!isRecord(server)||server.version!==1||server.build!==555||
     server.scope!=='registered-owned-profile'||server.complete!==true)
    bad('Incomplete authenticated owned profile');
  if(!isRecord(server.player)||!validUUID(playerId)||server.player.id!==playerId||
     typeof playerCode!=='string'||server.player.player_code!==playerCode||
     !/^SAO-[0-9A-F]{20}$/.test(playerCode))
    bad('Registered account receipt mismatch');
  const rank=validInt(server.player.rank,'player rank',1,255);
  const rankExp=validInt(server.player.rank_exp,'player EXP',0,Number.MAX_SAFE_INTEGER);
  const formationRevision=validInt(server.formation_revision,'formation revision',1,9007199254740990);
  validInt(server.player.diamonds,'wallet',0,Number.MAX_SAFE_INTEGER);
  if(!Array.isArray(server.inventory)||server.inventory.length===0||server.inventory.length>4096 ||
     !Array.isArray(server.party)||server.party.length===0||server.party.length>3)
    bad('Missing or unbounded owned inventory/party');
  if(!isRecord(local)||local.version!==1||local.build!==555||
     local.scope!=='client-character-identities-and-levels'||local.complete!==true||
     !Array.isArray(local.characters)||local.characters.length>4096 ||
     local.count!==local.characters.length)
    bad('Incomplete local native observation');

  const localByMaster=new Map(), localIds=new Set();
  for(const entry of local.characters){
    if(!isRecord(entry))bad('Bad local character');
    const master=validInt(entry.master_character_id,'local master',1,4294967295);
    const id=validInt(entry.id,'local owned ID',1,2147483647);
    validInt(entry.level,'local character level',1,1000);
    if(localByMaster.has(master)||localIds.has(id))bad('Ambiguous local mapping');
    localIds.add(id);localByMaster.set(master,entry);
  }

  const serverMasters=new Set(),backendOwnedIds=new Set(),mapped=[],missing=[];
  for(const entry of server.inventory){
    if(!isRecord(entry))bad('Bad owned inventory row');
    const master=validInt(entry.character_id,'server master',1,4294967295);
    const owned=validInt(entry.backend_owned_id,'backend owned ID',1,2147483647);
    const level=validInt(entry.level,'server character level',1,1000);
    const copies=validInt(entry.copies,'owned copies',1,Number.MAX_SAFE_INTEGER);
    if(serverMasters.has(master)||backendOwnedIds.has(owned))bad('Duplicate server ownership');
    serverMasters.add(master);backendOwnedIds.add(owned);
    const localCharacter=localByMaster.get(master);
    if(localCharacter){
      mapped.push({character_id:master,backend_owned_id:owned,
        local_owned_id:localCharacter.id,desired_level:level,
        dummy_generated_level:localCharacter.level,copies});
    }else missing.push({character_id:master,backend_owned_id:owned,desired_level:level});
  }
  const party=[],usedSlots=new Set(),usedPartyMasters=new Set();
  for(const item of server.party){
    if(!isRecord(item))bad('Bad party entry');
    const slot=validInt(item.slot,'party slot',1,3);
    const master=validInt(item.character_id,'party master',1,4294967295);
    const id=validInt(item.backend_owned_id,'party owned ID',1,2147483647);
    if(!serverMasters.has(master)||usedSlots.has(slot)||usedPartyMasters.has(master))
      bad('Party must contain distinct owned characters');
    if(!server.inventory.some(row=>row.character_id===master&&row.backend_owned_id===id))
      bad('Party owned-ID mismatch');
    usedSlots.add(slot);usedPartyMasters.add(master);
    party.push({slot,character_id:master,backend_owned_id:id,
      local_owned_id:localByMaster.get(master)?.id??null});
  }
  if(!usedSlots.has(1))bad('Owned first party member missing');
  const favorite=server.favorite_character_id;
  if(favorite!==null&&(!Number.isSafeInteger(favorite)||!serverMasters.has(favorite)))
    bad('Favourite is not owned');
  party.sort((a,b)=>a.slot-b.slot);
  return {
    scope:'registered-owned-roster-preview',version:1,build:555,
    identityMatched:true,player_rank:rank,rank_exp:rankExp,formation_revision:formationRevision,
    backendOwnedCount:server.inventory.length,localDummyDriverCount:local.characters.length,
    ignoredUnownedLocalCount:local.characters.length-mapped.length,
    mapped,missing,party,favorite_character_id:favorite,
    allOwnedMapped:missing.length===0&&party.every(p=>p.local_owned_id!==null),
    nativeMutationAllowed:false,backendMergeAllowed:false,scoutEnabled:false,
    idNamespaces:'master-id / backend-owned-id / local-dummy-owned-id are distinct'
  };
}
