/* SAOMD EU build 555 v0.5b: pure, fail-closed, read-only owned-UI projection.
 * This is NOT a native vector hook, live UI filter, roster commit, save import, or API call.
 * Caller supplies a COMPLETE authenticated /v1/owned-profile response, a COMPLETE
 * native identity observation, and player identity from the EXISTING verified receipt.
 * Local DummyDriver entries are mapping candidates ONLY; never ownership evidence.
 */
'use strict';
import {previewRegisteredOwnedRoster} from './registered_owned_roster_policy.mjs';

const fail=s=>{throw new Error(s);};
const isObj=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const validInt=(value,min,max)=>Number.isSafeInteger(value)&&value>=min&&value<=max;

export function previewRegisteredOwnedUiProjection(server, local, receipt) {
  // Reuse the existing complete identity, namespace, Party, favorite and count gate.
  const roster=previewRegisteredOwnedRoster(server,local,receipt);
  if(roster.identityMatched!==true||roster.nativeMutationAllowed!==false||
     roster.backendMergeAllowed!==false||roster.scoutEnabled!==false)
    fail('Roster preview safety contract mismatch');

  const byMaster=new Map(roster.mapped.map(x=>[x.character_id,x]));
  const slots=new Map(roster.party.map(p=>[p.character_id,p.slot]));
  const candidates=[];
  for(const row of server.inventory){
    if(!isObj(row)||typeof row.name!=='string'||row.name.length<1||
       typeof row.sprite_image!=='string'||!validInt(row.rarity,1,6))
      fail('Missing server character display metadata');
    const mapping=byMaster.get(row.character_id);
    if(!mapping)continue;
    if(mapping.backend_owned_id!==row.backend_owned_id||
       mapping.desired_level!==row.level||mapping.copies!==row.copies)
      fail('Owned metadata/namespace mapping mismatch');
    candidates.push({
      master_character_id:row.character_id,
      backend_owned_id:row.backend_owned_id,
      local_dummy_id_candidate:mapping.local_owned_id,
      name:row.name,rarity:row.rarity,sprite_image:row.sprite_image,
      // Authoritative server level. NEVER use mapping.dummy_generated_level.
      display_level:row.level,copies:row.copies,
      party_slot:slots.get(row.character_id)??null,
      is_favorite:row.character_id===roster.favorite_character_id,
    });
  }

  // No partial roster is safe as the native scene's authoritative selectable set.
  // A legitimately earned new master absent from DummyDriver needs a new native
  // instance/mapping strategy; do not silently hide it or import offline items.
  const ready=roster.allOwnedMapped&&candidates.length===roster.backendOwnedCount;
  if(ready&&roster.party.some(p=>p.local_owned_id===null))
    fail('Party cannot be projected without an owned native mapping');
  if(ready&&candidates.filter(x=>x.party_slot===1).length!==1)
    fail('Projected Party leader missing or duplicated');
  return {
    version:1,build:555,scope:'registered-owned-ui-projection-preview',
    status:ready?'complete-preview':'blocked-missing-native-model',
    // Safe operational rule: only a validated full set may be considered in future
    // scene-specific experiments. Preview readiness does NOT authorize any patch.
    fullProjectionAvailable:ready,
    serverOwnedCount:roster.backendOwnedCount,
    dummyGeneratedCount:roster.localDummyDriverCount,
    excludedUnownedDummyCount:roster.ignoredUnownedLocalCount,
    formation_revision:roster.formation_revision,player_rank:roster.player_rank,
    rank_exp:roster.rank_exp,
    entries:ready?candidates:[],
    missingOwnedMasters:ready?[]:roster.missing.map(x=>x.character_id),
    party:ready?roster.party.map(({slot,character_id,backend_owned_id,local_owned_id})=>
      ({slot,master_character_id:character_id,backend_owned_id,
        local_dummy_id_candidate:local_owned_id})):[],
    favorite_master_character_id:ready?roster.favorite_character_id:null,
    serverAuthenticatedReceiptMatched:true,
    nativeMutationAllowed:false,globalGameApiVectorMutationAllowed:false,
    nativeSaveModified:false,backendMergeAllowed:false,
    scoutEnabled:false,chargedDrawsEnabled:false,
    note:'Pure JS preview only; not wired into installed v0.5a or native UI.',
  };
}
