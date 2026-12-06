/* Pure ownership-to-native construction plan. NO native writes or APK claim.
 * Input MUST be the exact validated original v0.5a snapshot, not offline roster.
 * The native adapter must independently prove creation/readback before release.
 */
'use strict';
export function planOwnedNativeRoster(verified) {
  const fail = () => { throw new Error('R5 owned native roster plan rejected'); };
  if (!verified || verified.scope !== 'r5-validated-in-process-owned-snapshot' ||
      verified.originalV05aVerifierPassed !== true || verified.build !== 555 ||
      !Number.isSafeInteger(verified.formationRevision) ||
      !Array.isArray(verified.entries) || !Array.isArray(verified.party) ||
      verified.entries.length < 1 || verified.entries.length > 4096 ||
      verified.count !== verified.entries.length) fail();
  const ids = new Set(), backendIds = new Set();
  const raw = verified.entries.map(e => {
    if (!e || !Number.isSafeInteger(e.masterId) || e.masterId < 1 ||
        !Number.isSafeInteger(e.backendOwnedId) || e.backendOwnedId < 1 ||
        e.backendOwnedId > 0x7fffffff ||
        !Number.isSafeInteger(e.authoritativeLevel) ||
        e.authoritativeLevel < 1 || e.authoritativeLevel > 1000 ||
        !Number.isSafeInteger(e.rarity) || e.rarity < 1 || e.rarity > 6 ||
        ids.has(e.masterId) || backendIds.has(e.backendOwnedId)) fail();
    ids.add(e.masterId); backendIds.add(e.backendOwnedId);
    return {masterId:e.masterId,backendOwnedId:e.backendOwnedId,
      level:e.authoritativeLevel,rarity:e.rarity};
  });
  if (!ids.has(11001) || raw.find(e=>e.masterId===11001).rarity!==1) fail();
  // Native UserCharacter+0x10 is a compact game-local ID namespace.
  // Never copy Supabase/backend-owned IDs into it.  Kirito is 1; remaining
  // owned characters are ranked by immutable acquisition/backend-owned ID.
  // Reordering the profile cannot renumber an existing owner, and normal
  // later acquisitions append at the next compact local ID.
  const nonStarter=raw.filter(e=>e.masterId!==11001)
    .sort((a,b)=>a.backendOwnedId-b.backendOwnedId);
  const localByMaster=new Map([[11001,1]]);
  nonStarter.forEach((e,i)=>localByMaster.set(e.masterId,i+2));
  const localIds=new Set();
  const entries=raw.map(e=>{
    const localId=localByMaster.get(e.masterId);
    if(!Number.isSafeInteger(localId)||localId<1||localId>4096||
       localIds.has(localId)) fail();
    localIds.add(localId);
    return Object.freeze({localId,...e});
  });
  const byMaster = new Map(entries.map(e => [e.masterId, e]));
  const slots = new Set(), selected = new Set();
  const party = verified.party.map(p => {
    if (!p || !Number.isSafeInteger(p.slot) || p.slot < 1 || p.slot > 3 ||
        slots.has(p.slot) || selected.has(p.masterId) || !byMaster.has(p.masterId)) fail();
    slots.add(p.slot); selected.add(p.masterId);
    return Object.freeze({slot:p.slot, localId:byMaster.get(p.masterId).localId});
  }).sort((a,b) => a.slot-b.slot);
  if (!slots.has(1) || party.length > 3 ||
      (verified.favoriteMasterId !== null &&
       !byMaster.has(verified.favoriteMasterId))) fail();
  return Object.freeze({kind:'authenticated-owned-native-construction-plan',
    formationRevision:verified.formationRevision,
    entries:Object.freeze(entries), party:Object.freeze(party),
    favoriteLocalId:verified.favoriteMasterId === null ? null :
      byMaster.get(verified.favoriteMasterId).localId,
    expectedNativeCount:entries.length, nativeApplied:false});
}
