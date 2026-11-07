// Archive reconstruction only. No character inventory, formation or payment API.
export class WeaponScoutError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}
const reject = (message, status = 422) => { throw new WeaponScoutError(status, message); };
const int = (n, min, max) => Number.isSafeInteger(n) && n >= min && n <= max;
const digest = s => typeof s === 'string' && /^[a-f0-9]{64}$/.test(s);
export const uuid = s => typeof s === 'string' && /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/.test(s);
function fields(value, keys) {
  if (!value || Array.isArray(value) || typeof value !== 'object' ||
      Object.keys(value).sort().join(',') !== [...keys].sort().join(',')) reject('Invalid weapon request fields');
}
export function canonical(value) {
  if (Array.isArray(value)) return '[' + value.map(canonical).join(',') + ']';
  if (value && typeof value === 'object') return '{' + Object.keys(value).sort().map(k => JSON.stringify(k) + ':' + canonical(value[k])).join(',') + '}';
  if (value === null || typeof value === 'string' || typeof value === 'boolean' || Number.isSafeInteger(value)) return JSON.stringify(value);
  reject('Unsupported canonical value');
}
export async function sha256(value) {
  const bytes = typeof value === 'string' ? value : canonical(value);
  return [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(bytes)))].map(n => n.toString(16).padStart(2, '0')).join('');
}
export function validatePool(source) {
  if (source?.schema !== 1 || source.id !== 'archived-start-dash-weapons-v1' ||
      source.ruleStatus !== 'archived-reconstruction-not-verified-official-server' ||
      source.single?.count !== 1 || source.single?.diamonds !== 15 || source.multi?.count !== 11 || source.multi?.diamonds !== 150 ||
      source.guaranteedRarity !== null || source.duplicatePolicy !== 'separate-owned-equipment-instance' ||
      !digest(source.equipmentMasterSha256) || !Array.isArray(source.groups) || source.groups.length !== 3) reject('Invalid archive configuration', 409);
  const seen = new Set();
  for (const [index, group] of source.groups.entries()) {
    const rarity = index + 2;
    if (group.rarity !== rarity || group.basisPoints !== [7100, 2500, 400][index] || group.withinTier !== 'uniform' ||
        !Array.isArray(group.weapons) || group.weapons.length !== [24, 26, 13][index]) reject('Invalid archive tier', 409);
    for (const row of group.weapons) {
      if (!int(row.equipmentId, 1, 2147483647) || seen.has(row.equipmentId) || row.rarity !== rarity ||
          !int(row.category, 1, 9) || typeof row.name !== 'string' || !row.name.endsWith(' R' + rarity)) reject('Invalid archive equipment', 409);
      seen.add(row.equipmentId);
    }
  }
  // Freeze caller-owned mutable data before it can become a priced catalogue.
  return JSON.parse(JSON.stringify(source));
}
// Reuse the original signed lower tiers and the documented archive rates.
// An R4 in this rotation is one of the five advertised Wind weapons.
export async function windRotation(base, row) {
  if (row?.id !== 'archived-refreshing-wind-weapons-10031-v1' || row.clientId !== 1555101 ||
      row.art?.kind !== 'scheduled-original' || row.art?.key !== '10031_weapon_top_s.png' ||
      !Array.isArray(row.featured) || row.featured.length !== 5) reject('Invalid Wind rotation', 409);
  const start = Date.parse(row.startsAt), end = Date.parse(row.endsAt);
  if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start ||
      row.featured.some(w => w.rarity !== 4 || w.category !== 1 || !int(w.equipmentId,1,2147483647) || !w.name.endsWith(' R4')) ||
      new Set(row.featured.map(w=>w.equipmentId)).size !== 5) reject('Invalid Wind rotation entries',409);
  const groups = [...base.groups.slice(0,2), {...base.groups[2],weapons:row.featured}];
  const source = {...base,...row,groups};
  return {source,digest:await sha256(source),start,end};
}
export function weaponRotationState(rotation, now) {
  return now < rotation.start ? 'upcoming' : now < rotation.end ? 'active' : 'ended';
}
export function validateDraw(input) {
  const tutorial = input?.mode === 'tutorial-equipment-v1';
  fields(input, ['version', 'build', 'request_key', 'catalog_digest', 'count', 'expected_balance', 'native_owner', 'formation_digest', 'character_digest', 'equipment_capacity', 'equipment', ...(tutorial ? ['mode'] : [])]);
  if (tutorial && input.count !== 1) reject('Tutorial is one free weapon');
  if (input.version !== 1 || input.build !== 555 || !uuid(input.request_key) || !digest(input.catalog_digest) ||
      ![1, 11].includes(input.count) || !int(input.expected_balance, 0, 2147483647) ||
      typeof input.native_owner !== 'string' || !/^[1-9][0-9]{0,19}$/.test(input.native_owner) || BigInt(input.native_owner) > 18446744073709551615n ||
      !digest(input.formation_digest) || !digest(input.character_digest) || !int(input.equipment_capacity, 1, 10000) ||
      !Array.isArray(input.equipment) || input.equipment.length > input.equipment_capacity) reject('Invalid weapon Scout request');
  let previous = 0;
  for (const row of input.equipment) {
    fields(row, ['id', 'master_equipment_id', 'level', 'favorite']);
    if (!int(row.id, previous + 1, 2147483647) || !int(row.master_equipment_id, 1, 2147483647) ||
        !int(row.level, 1, 1000) || typeof row.favorite !== 'boolean') reject('Invalid existing equipment witness');
    previous = row.id;
  }
  return JSON.parse(JSON.stringify(input));
}
// Rejection sampling, including a bounded failure path for a broken RNG.
export function randomBelow(bound, random = () => crypto.getRandomValues(new Uint32Array(1))[0]) {
  if (!int(bound, 1, 2147483647)) reject('Invalid random bound', 409);
  const cap = 4294967296 - 4294967296 % bound;
  for (let i = 0; i < 128; ++i) {
    const n = random();
    if (!int(n, 0, 4294967295)) reject('Random source failed', 503);
    if (n < cap) return n % bound;
  }
  reject('Random source unavailable', 503);
}
export function pickWeapon(source, random) {
  let ticket = randomBelow(10000, random);
  for (const group of source.groups) {
    if (ticket < group.basisPoints) return group.weapons[randomBelow(group.weapons.length, random)];
    ticket -= group.basisPoints;
  }
  reject('Archive pool unavailable', 409);
}
export function expectedWeaponWitness(request, receipt) {
  const equipment = [...request.equipment, ...receipt.results.map(r => ({id: r.native_id, master_equipment_id: r.master_equipment_id, level: r.level, favorite: r.favorite}))].sort((a, b) => a.id - b.id);
  return {native_owner: request.native_owner, wallet: receipt.balance, equipment_capacity: request.equipment_capacity,
    formation_digest: request.formation_digest, character_digest: request.character_digest, equipment};
}
// Repository methods below run under ONE locked player transaction. Replays
// return the immutable receipt even when rollout/catalogue later changes.
export async function drawWeapon(tx, owner, request, catalogue, fingerprint, random) {
  request = validateDraw(request);
  if (!uuid(owner) || !digest(fingerprint) || !digest(catalogue?.digest)) reject('Invalid weapon transaction context');
  const player = await tx.lockPlayer(owner);
  if (!player?.registered || !int(player.diamonds, 0, 2147483647)) reject('Registered account required', 409);
  const old = await tx.findDraw(owner, request.request_key);
  if (old) {
    if (old.fingerprint !== fingerprint) reject('Request key was used for a different draw', 409);
    return old.receipt;
  }
  const tutorial = request.mode === 'tutorial-equipment-v1';
  if (request.catalog_digest !== catalogue.digest) reject('Weapon catalogue changed', 409);
  if (String(player.native_owner) !== request.native_owner) reject('Native owner mismatch', 409);
  const rotationState=catalogue.rotationState?.();
  if (rotationState === 'ended' && !tutorial) {
    return {scope:'registered-weapon-rotation-ended',owner,request_key:request.request_key,catalog_digest:catalogue.digest};
  }
  if (rotationState === 'upcoming' || (tutorial && rotationState))
    reject('Weapon rotation unavailable',409);
  if (await tx.pendingDraw(owner)) reject('Previous weapon delivery is pending', 409);
  if (tutorial) {
    if (!await tx.tutorialEligible(owner) || await tx.tutorialClaimed(owner)) reject('Equipment tutorial unavailable or already claimed', 409);
  } else {
    const gate = await tx.rollout(owner);
    if (gate?.enabled !== true || ![1, 11].includes(gate.max_count) || request.count > gate.max_count) reject('Weapon delivery is not activated', 409);
  }
  if (player.diamonds !== request.expected_balance) reject('Wallet changed; refresh before drawing', 409);
  const cost = tutorial ? 0 : (request.count === 1 ? 15 : 150);
  if (player.diamonds < cost) reject('Not enough diamonds', 409);
  if (request.equipment.length + request.count > request.equipment_capacity) reject('Equipment storage is full', 409);
  let native = Math.max(request.equipment.at(-1)?.id ?? 0, await tx.maxNativeID(owner));
  if (!int(native, 0, 2147483647 - request.count)) reject('Equipment identity range exhausted', 409);
  const results = [];
  for (let i = 0; i < request.count; ++i) {
    const item = pickWeapon(catalogue.source, random);
    results.push({ native_id: ++native, master_equipment_id: item.equipmentId, rarity: item.rarity, level: 1, favorite: false });
  }
  const receipt = { version: 1, build: 555, scope: 'registered-weapon-scout-receipt', owner,
    request_key: request.request_key, draw_id: crypto.randomUUID(), catalog_digest: catalogue.digest,
    request_fingerprint: fingerprint, count: request.count, cost, balance: player.diamonds - cost, results };
  receipt.expected_native_digest = await sha256(expectedWeaponWitness(request, receipt));
  await tx.saveDraw(owner, request.request_key, fingerprint, receipt, results, request);
  await tx.debit(owner, cost, player.diamonds);
  return receipt;
}
export function validateAcknowledgement(input) {
  fields(input, ['request_key', 'draw_id', 'native_after_digest']);
  if (!uuid(input.request_key) || !uuid(input.draw_id) || !digest(input.native_after_digest)) reject('Invalid weapon acknowledgement');
  return {...input};
}
export async function acknowledgeWeapon(tx, owner, input) {
  input = validateAcknowledgement(input);
  if (!uuid(owner)) reject('Invalid weapon acknowledgement owner');
  const player = await tx.lockPlayer(owner);
  if (!player?.registered) reject('Registered account required', 409);
  const row = await tx.findDraw(owner, input.request_key), r = row?.receipt;
  if (!r || r.owner !== owner || r.request_key !== input.request_key || r.draw_id !== input.draw_id ||
      r.expected_native_digest !== input.native_after_digest || (row.nativeAfterDigest && row.nativeAfterDigest !== input.native_after_digest)) reject('Weapon readback does not match receipt', 409);
  await tx.markAcknowledged(owner, input.request_key, input.draw_id, input.native_after_digest);
  return {version: 1, build: 555, scope: 'registered-weapon-scout-ack', owner,
    request_key: input.request_key, draw_id: input.draw_id, acknowledged: true};
}
