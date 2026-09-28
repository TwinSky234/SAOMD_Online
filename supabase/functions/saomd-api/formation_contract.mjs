/* Authenticated registration-only formation writes. These validators are pure;
 * storage must still verify SAME-PLAYER ownership inside a locked transaction.
 * Character IDs are catalogue master IDs, never backend/native owned-item IDs.
 */
const fail = (message) => { throw new Error(message); };
const object = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);
const integer = (value, field, min, max) =>
  Number.isSafeInteger(value) && value >= min && value <= max ? value : fail('Invalid ' + field);
function onlyKeys(value, names) {
  if (!object(value)) fail('Object required');
  if (Object.keys(value).some(k => !names.includes(k))) fail('Unexpected field');
}
const revision = (value) => integer(value, 'expected_revision', 1, 9007199254740989);
const master = (value) => integer(value, 'character_id (master)', 1, 4294967295);

export function validatePartyChange(request) {
  onlyKeys(request, ['expected_revision', 'slots']);
  const expectedRevision = revision(request.expected_revision);
  if (!Array.isArray(request.slots) || request.slots.length < 1 || request.slots.length > 3)
    fail('A party requires 1 to 3 selected slots');
  const slots = new Set(), masters = new Set(), party = [];
  for (const input of request.slots) {
    onlyKeys(input, ['slot', 'character_id']);
    const slot = integer(input.slot, 'party slot', 1, 3);
    const character_id = master(input.character_id);
    if (slots.has(slot) || masters.has(character_id)) fail('Duplicate party slot or character');
    slots.add(slot); masters.add(character_id);
    party.push({slot, character_id});
  }
  if (!slots.has(1)) fail('Party must include a first member');
  party.sort((a, b) => a.slot - b.slot);
  return {expectedRevision, party, masters: [...masters]};
}

export function validateFavoriteChange(request) {
  onlyKeys(request, ['expected_revision', 'character_id']);
  const expectedRevision = revision(request.expected_revision);
  if (!Object.hasOwn(request, 'character_id')) fail('Missing character_id');
  const character_id = request.character_id === null ? null : master(request.character_id);
  return {expectedRevision, character_id};
}

// Ownership is an authenticated DATABASE property, never inferred from the
// 952 DummyDriver objects; this extra guard complements the composite SQL FK.
export function requireOwnedMasters(selectedMasters, serverInventoryRows) {
  if (!Array.isArray(selectedMasters) || !Array.isArray(serverInventoryRows)) fail('Missing ownership data');
  const owned = new Map();
  for (const entry of serverInventoryRows) {
    if (!object(entry)) fail('Invalid owned row');
    const id = master(entry.character_id);
    const backendOwnedId = integer(entry.native_id, 'backend owned ID', 1, 2147483647);
    if (owned.has(id)) fail('Duplicate owned character');
    owned.set(id, backendOwnedId);
  }
  if (selectedMasters.some(id => !owned.has(id))) fail('Character is not owned by this player');
  return owned;
}
