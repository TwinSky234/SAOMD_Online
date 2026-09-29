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
  const ids = new Set(), backendIds = new Set(), localIds = new Set();
  const entries = verified.entries.map((e, i) => {
    if (!e || !Number.isSafeInteger(e.masterId) || e.masterId < 1 ||
        !Number.isSafeInteger(e.backendOwnedId) || e.backendOwnedId < 1 ||
        !Number.isSafeInteger(e.authoritativeLevel) ||
        e.authoritativeLevel < 1 || e.authoritativeLevel > 1000 ||
        !Number.isSafeInteger(e.rarity) || e.rarity < 1 || e.rarity > 6 ||
        ids.has(e.masterId) || backendIds.has(e.backendOwnedId)) fail();
    // The original Scout native handler copies user_data_id into character+0x10.
    // Keep its backend-owned identity stable across inventory order/restarts.
    // K1 already constructed the one original starter with local ID 1.
    const localId = e.masterId === 11001 ? 1 : e.backendOwnedId;
    if (localIds.has(localId) || localId > 0x7fffffff) fail();
    ids.add(e.masterId); backendIds.add(e.backendOwnedId);localIds.add(localId);
    return Object.freeze({localId, masterId:e.masterId,
      backendOwnedId:e.backendOwnedId, level:e.authoritativeLevel,
      rarity:e.rarity});
  });
  if (!ids.has(11001) || entries.find(e=>e.masterId===11001).rarity!==1) fail();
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
