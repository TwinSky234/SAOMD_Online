/**
 * SAOMD EU build555 R5: pure selector for a *temporary native UI pointer vector*.
 *
 * This module never discovers ownership from local DummyDriver, accesses game
 * memory, saves player data, changes party/favourite, or installs hooks.
 * Only a fully verified authenticated R5 owned-scene plan may select entries.
 * The bridge must ensure plan is from the current same-account server snapshot.
 *
 * IMPORTANT: pointerHandle is an opaque native pointer representation supplied
 * by an adapter AFTER validating every entry pointer. This module doesn't
 * dereference pointerHandle or take ownership of any character object.
 */
'use strict';

const fail = s => { throw new Error('R5 scoped pointer projection STOP: ' + s); };
const record = x => x !== null && typeof x === 'object' && !Array.isArray(x);
const id = x => Number.isSafeInteger(x) && x >= 1 && x <= 0xffffffff;
const MAX_NATIVE = 4096;

export function selectR5OwnedUiPointers(plan, nativeRows) {
  if (!record(plan) || plan.scope !== 'r5-owned-scene-offline-plan-only' ||
      plan.build !== 555 || plan.androidUiImplemented !== false ||
      plan.sharedGlobalRosterModified !== false || plan.backendWritten !== false ||
      plan.scoutEnabled !== false || plan.backendSnapshotRequired !== true ||
      plan.nativeReceiverRva !== '0x11abc4c' ||
      !Array.isArray(plan.visible) ||
      !Number.isSafeInteger(plan.expectedVisibleCount) ||
      plan.expectedVisibleCount < 1 || plan.expectedVisibleCount > MAX_NATIVE ||
      plan.visible.length !== plan.expectedVisibleCount)
    fail('incomplete or wrong-scope authenticated scene plan');
  if (!Array.isArray(nativeRows) || nativeRows.length > MAX_NATIVE || nativeRows.length < 1)
    fail('invalid full scoped native source list');

  const owned = new Map();
  for (const entry of plan.visible) {
    if (!record(entry) || !id(entry.master_character_id) ||
        !id(entry.local_pointer_identity_candidate_id) ||
        !Number.isSafeInteger(entry.authoritative_display_level) ||
        entry.authoritative_display_level < 1 ||
        owned.has(entry.master_character_id))
      fail('ambiguous or invalid authoritative owned entry');
    owned.set(entry.master_character_id, entry);
  }

  const selected = [], seenMasters = new Set(), seenOpaquePointers = new Set();
  for (const entry of nativeRows) {
    if (!record(entry) || !id(entry.master_character_id) ||
        typeof entry.pointerKey !== 'string' || entry.pointerKey.length < 1 ||
        entry.pointerKey.length > 80 || entry.pointerHandle === null ||
        entry.pointerHandle === undefined)
      fail('malformed or unreadable native candidate');
    if (seenOpaquePointers.has(entry.pointerKey))
      fail('reused native object pointer in source vector');
    seenOpaquePointers.add(entry.pointerKey);

    // Unowned candidates never become owned merely because they existed
    // among generated DummyDriver objects.
    if (!owned.has(entry.master_character_id)) continue;
    if (seenMasters.has(entry.master_character_id))
      fail('duplicate native candidate for server-owned master');
    seenMasters.add(entry.master_character_id);
    const authoritative = owned.get(entry.master_character_id);
    selected.push(Object.freeze({
      master_character_id:entry.master_character_id,
      pointerKey:entry.pointerKey,
      pointerHandle:entry.pointerHandle,
      backend_owned_id:authoritative.backend_owned_id,
      authoritative_display_level:authoritative.authoritative_display_level,
    }));
  }
  if (selected.length !== owned.size)
    fail('server-owned native model absent; refuse partial visible inventory');

  // Keep the ORIGINAL UI-filtered/sorted order. The native receiver iterates
  // these 8-byte pointers, but it doesn't own/delete underlying game objects.
  return Object.freeze({
    scope:'r5-transient-owned-pointer-vector',
    receiverRva:'0x11abc4c',
    expectedCount:selected.length,
    excludedUnownedSourceCount:nativeRows.length-selected.length,
    entries:Object.freeze(selected),
    sourceVectorMutationAllowed:false,
    sourceCharacterObjectMutationAllowed:false,
    nativeSaveModified:false,
    backendWritten:false,
    levelOverlayImplemented:false,
    note:'Candidate transient input only. Requires authenticated Java bridge, native lifetime guards, UI count/level wiring and Android testing.'
  });
}
