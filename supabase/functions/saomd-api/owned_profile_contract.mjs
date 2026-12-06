/* Registered-account read model: never infer ownership from DummyDriver roster. */
const fail = (message) => { throw new Error(message); };
const integer = (value, name, min, max) =>
  Number.isSafeInteger(value) && value >= min && value <= max
    ? value : fail('Invalid ' + name);

export function mayMergeOfflineRoster(playerCode) {
  // Only explicitly legacy accounts may use the older DummyDriver baseline tool.
  // Unknown/missing identity must fail closed.
  return playerCode === null;
}

export function ownedProfileFromRows(rows) {
  if (!Array.isArray(rows) || rows.length === 0) fail('Profile unavailable');
  const first = rows[0];
  if (typeof first.player_code !== 'string' || !/^SAO-[A-F0-9]{20}$/.test(first.player_code))
    fail('Registration required');
  const rank = integer(first.player_rank, 'rank', 1, 255);
  const exp = integer(first.rank_exp, 'rank EXP', 0, Number.MAX_SAFE_INTEGER);
  const diamonds = integer(first.diamonds, 'diamonds', 0, Number.MAX_SAFE_INTEGER);
  const formationRevision = integer(first.formation_revision, 'formation revision', 1, 9007199254740990);
  if (typeof first.player_id !== 'string' || typeof first.display_name !== 'string')
    fail('Invalid player');
  const inventory = [], party = [], masters = new Set(), slots = new Set(), ownedIds = new Set();
  for (const row of rows) {
    if (row.player_id !== first.player_id || row.player_code !== first.player_code ||
        row.player_rank !== rank || row.rank_exp !== exp ||
        row.favorite_character_id !== first.favorite_character_id ||
        row.formation_revision !== formationRevision)
      fail('Inconsistent player snapshot');
    const id = integer(row.character_id, 'master character ID', 1, 4294967295);
    const backendId = integer(row.native_id, 'backend-owned ID', 1, 2147483647);
    const level = integer(row.level, 'character level', 1, 1000);
    const copies = integer(row.copies, 'copies', 1, Number.MAX_SAFE_INTEGER);
    const rarity = integer(row.rarity, 'rarity', 1, 6);
    if (masters.has(id) || ownedIds.has(backendId)) fail('Duplicate ownership');
    if (typeof row.character_name !== 'string' || row.character_name.length === 0 ||
        typeof row.sprite_image !== 'string')
      fail('Incomplete character metadata');
    masters.add(id); ownedIds.add(backendId);
    inventory.push({character_id:id, backend_owned_id:backendId,
      name:row.character_name, rarity, sprite_image:row.sprite_image, level, copies});
    if (row.party_slot !== null) {
      const slot = integer(row.party_slot, 'party slot', 1, 3);
      if (slots.has(slot)) fail('Duplicate party slot');
      slots.add(slot); party.push({slot,character_id:id,backend_owned_id:backendId});
    }
  }
  // A playable profile needs at least one genuinely owned party leader.
  if (!slots.has(1)) fail('Owned leader not initialized');
  const favorite = first.favorite_character_id;
  if (favorite !== null && (!Number.isSafeInteger(favorite) || !masters.has(favorite)))
    fail('Favorite is not owned');
  party.sort((a,b)=>a.slot-b.slot);
  const title = first.display_title_id;
  return {version:1, build:555, scope:'registered-owned-profile', complete:true,
    player:{id:first.player_id, player_code:first.player_code,
      display_name:first.display_name,rank,rank_exp:exp,diamonds,
      ...(typeof first.profile_comment==='string'?{profile_comment:first.profile_comment}:{}),
      ...(title!=null?{display_title_id:integer(title,'display title',0,2147483647)}:{})},
    favorite_character_id:favorite, formation_revision:formationRevision, inventory, party,
    // Backend-owned integer IDs are not DummyDriver's original local IDs.
    id_namespace:'backend-owned-ids-not-native-save-ids'};
}
