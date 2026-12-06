const encoder = new TextEncoder();
const passwordIterations = 600_000;
const shaPattern = /^[a-f0-9]{64}$/;
const idPattern = /^[A-F0-9]{20}$/;
const claimPattern = /^[A-Za-z0-9_-]{43}$/;
const maxPacketBytes = 2 * 1024 * 1024;
const platforms = new Set(['ios', 'android']);

export class DeviceTransferError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const badInput = () => new DeviceTransferError(422, 'Invalid data transfer request');
const unavailable = () => new DeviceTransferError(404, 'Transfer ID or password is invalid or expired');
const object = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const integer = (value, min, max) => Number.isSafeInteger(value) && value >= min && value <= max;
const hex = bytes => Array.from(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
const randomHex = size => hex(crypto.getRandomValues(new Uint8Array(size)));
const digest = async value => hex(new Uint8Array(await crypto.subtle.digest('SHA-256', encoder.encode(value))));

function matches(value, pattern) {
  return typeof value === 'string' && pattern.test(value);
}

function fields(input, allowed) {
  if (!object(input) || Object.keys(input).length !== allowed.length ||
      allowed.some(field => !Object.hasOwn(input, field))) throw badInput();
}

function checkPassword(password) {
  if (!matches(password, /^[A-Za-z0-9]{8,32}$/)) throw badInput();
}

async function passwordHash(password, salt) {
  const key = await crypto.subtle.importKey('raw', encoder.encode(password), 'PBKDF2', false, ['deriveBits']);
  const derived = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', hash: 'SHA-256', salt: encoder.encode(salt), iterations: passwordIterations }, key, 256,
  );
  return hex(new Uint8Array(derived));
}

function sameHash(a, b) {
  if (!matches(a, shaPattern) || !matches(b, shaPattern)) return false;
  let difference = 0;
  for (let i = 0; i < a.length; ++i) difference |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return difference === 0;
}

function validatePacket(packet, player) {
  if (!object(packet) || packet.version !== 1 || !object(packet.snapshot) || !object(packet.tutorial) ||
      encoder.encode(JSON.stringify(packet)).length > maxPacketBytes) throw badInput();
  const { snapshot, tutorial } = packet;
  const profile = snapshot.backend_profile?.player;
  if (profile?.id !== player.id || profile.player_code !== player.player_code ||
      !object(snapshot.payload?.user?.info) || !Array.isArray(snapshot.payload.character) ||
      !Array.isArray(snapshot.payload.equipment) || !Array.isArray(snapshot.payload.party) ||
      !Array.isArray(snapshot.mapping) || !object(snapshot.preferences) || !object(snapshot.identity) ||
      !matches(snapshot.identity.native_user_id, /^[1-9][0-9]{8,9}$/) ||
      !Array.isArray(tutorial.ids) || tutorial.ids.length > 512 ||
      !Array.isArray(tutorial.progress) || tutorial.progress.length > 128 ||
      typeof tutorial.complete !== 'boolean') throw badInput();
  const ids = new Set(tutorial.ids);
  if (ids.size !== tutorial.ids.length || tutorial.ids.some(id => !integer(id, 1, 4294967295))) throw badInput();
  const progress = new Set();
  for (const row of tutorial.progress) {
    fields(row, ['tutorial_type', 'tutorial_version', 'step', 'clear_state']);
    if (!integer(row.tutorial_type, 1, 4294967295) || progress.has(row.tutorial_type) ||
        !integer(row.tutorial_version, 0, 2147483647) || !integer(row.step, 0, 2147483647) ||
        !integer(row.clear_state, 0, 1) || (row.clear_state && !ids.has(row.tutorial_type))) throw badInput();
    progress.add(row.tutorial_type);
  }
}

async function lockPlayer(db, id) {
  const [player] = await db`select id, player_code, display_name, diamonds, token_sha256, transfer_platform
    from saomd.players where id=${id} for update`;
  return player;
}

async function lockTransfer(db, transferId) {
  // Issue, preview and completion all lock the player before the transfer.
  const [reference] = await db`select player_id from saomd.device_transfers where transfer_id=${transferId}`;
  if (!reference) return {};
  const player = await lockPlayer(db, reference.player_id);
  const [transfer] = await db`select *, expires_at > now() as active, claim_expires_at > now() as claim_active,
      retry_at > now() as cooling_down
    from saomd.device_transfers where player_id=${reference.player_id} and transfer_id=${transferId} for update`;
  return { player, transfer };
}

async function assertCurrentSnapshot(db, player, packet) {
  const [progress] = await db`select f.revision, p.player_rank, p.rank_exp, i.native_user_id,
      exists(select 1 from saomd.gameplay_receipts where player_id=f.player_id and acknowledged_at is null) or
      exists(select 1 from saomd.weapon_scout_draws where player_id=f.player_id and acknowledged_at is null) as pending,
      w.gold
    from saomd.player_formation_revisions f
    join saomd.player_progress p using (player_id) join saomd.multiplayer_identities i using (player_id)
    left join saomd.gameplay_wallets w on w.player_id=f.player_id
    where f.player_id=${player.id}`;
  const { backend_profile: profile, identity, wallet, payload } = packet.snapshot;
  if (!progress || progress.pending || Number(progress.revision) !== profile.formation_revision ||
      Number(progress.player_rank) !== profile.player.rank || Number(progress.rank_exp) !== profile.player.rank_exp ||
      Number(progress.native_user_id) !== Number(identity.native_user_id) ||
      (progress.gold !== null && Number(progress.gold) !== payload.user.info.gold) ||
      wallet !== Number(player.diamonds) || profile.player.diamonds !== wallet)
    throw new DeviceTransferError(409, 'The source save changed. Create a fresh Transfer ID on the original device.');
}

export async function issueDeviceTransfer(db, owner, credentialHash, input) {
  fields(input, ['platform', 'password', 'packet']);
  if (!platforms.has(input.platform)) throw badInput();
  checkPassword(input.password);
  const transferId = randomHex(10).toUpperCase();
  const salt = randomHex(16);
  const hash = await passwordHash(input.password, salt);
  return db.begin(async tx => {
    const player = await lockPlayer(tx, owner);
    if (!player?.player_code || !sameHash(player.token_sha256, credentialHash))
      throw new DeviceTransferError(401, 'Registered account required');
    if (player.transfer_platform && player.transfer_platform !== input.platform)
      throw new DeviceTransferError(409, 'Use the device that currently holds this account.');
    validatePacket(input.packet, player);
    await assertCurrentSnapshot(tx, player, input.packet);
    await tx`update saomd.players set transfer_platform=${input.platform} where id=${owner}`;
    // Reissuing a Transfer ID invalidates the previous code and any uncommitted claim.
    await tx`delete from saomd.device_transfers where player_id=${owner}`;
    const [saved] = await tx`insert into saomd.device_transfers
      (player_id,transfer_id,source_platform,source_credential_hash,password_salt,password_hash,packet,expires_at)
      values(${owner},${transferId},${input.platform},${credentialHash},${salt},${hash},
        ${JSON.stringify(input.packet)}::text::jsonb,now() + interval '7 days')
      returning expires_at`;
    return { transfer_id: transferId, expires_at: saved.expires_at };
  });
}

export async function previewDeviceTransfer(db, input) {
  fields(input, ['transfer_id', 'password', 'platform', 'claim_key', 'credential_hash']);
  if (!matches(input.transfer_id, idPattern) || !matches(input.claim_key, claimPattern) ||
      !matches(input.credential_hash, shaPattern) || !platforms.has(input.platform)) throw badInput();
  checkPassword(input.password);
  const claimHash = await digest(input.claim_key);
  const result = await db.begin(async tx => {
    const { player, transfer } = await lockTransfer(tx, input.transfer_id);
    if (!transfer?.active || transfer.completed_at || !player ||
        !sameHash(player.token_sha256, transfer.source_credential_hash)) return null;
    if (transfer.cooling_down) return { throttled: true };
    const hash = await passwordHash(input.password, transfer.password_salt);
    if (!sameHash(hash, transfer.password_hash)) {
      await tx`update saomd.device_transfers set attempts=case when attempts=8 then 1 else attempts+1 end,
        retry_at=case when attempts=7 then now() + interval '15 minutes' else null end
        where player_id=${player.id}`;
      return null;
    }
    if (sameHash(player.token_sha256, input.credential_hash)) throw badInput();
    validatePacket(transfer.packet, player);
    await assertCurrentSnapshot(tx, player, transfer.packet);
    const [saved] = await tx`update saomd.device_transfers set claim_hash=${claimHash},
      destination_credential_hash=${input.credential_hash}, destination_platform=${input.platform},
      preview_diamonds=${player.diamonds}, claim_expires_at=now() + interval '20 minutes', attempts=0, retry_at=null
      where player_id=${player.id} returning claim_expires_at`;
    return { transfer_id: input.transfer_id, player_id: player.id, player_code: player.player_code,
      display_name: player.display_name, diamonds: Number(player.diamonds),
      source_platform: transfer.source_platform, destination_platform: input.platform,
      diamonds_lost: transfer.source_platform === input.platform ? 0 : Number(player.diamonds),
      claim_expires_at: saved.claim_expires_at, packet: transfer.packet };
  });
  if (result?.throttled) throw new DeviceTransferError(429, 'Too many attempts. Try again in 15 minutes.');
  if (!result) throw unavailable();
  return result;
}

export async function completeDeviceTransfer(db, input) {
  fields(input, ['transfer_id', 'claim_key', 'confirm_diamond_loss']);
  if (!matches(input.transfer_id, idPattern) || !matches(input.claim_key, claimPattern) ||
      typeof input.confirm_diamond_loss !== 'boolean') throw badInput();
  const claimHash = await digest(input.claim_key);
  return db.begin(async tx => {
    const { player, transfer } = await lockTransfer(tx, input.transfer_id);
    if (!transfer || !player || !sameHash(claimHash, transfer.claim_hash)) throw unavailable();
    if (transfer.completed_at && sameHash(player.token_sha256, transfer.destination_credential_hash))
      return transfer.receipt;
    if (!transfer.active || !transfer.claim_active || !sameHash(player.token_sha256, transfer.source_credential_hash))
      throw unavailable();
    const crossPlatform = transfer.source_platform !== transfer.destination_platform;
    if (crossPlatform && !input.confirm_diamond_loss)
      throw new DeviceTransferError(409, 'Confirm the loss of Memory Diamonds before transferring to a different OS.');
    await assertCurrentSnapshot(tx, player, transfer.packet);
    if (Number(player.diamonds) !== Number(transfer.preview_diamonds))
      throw new DeviceTransferError(409, 'The diamond balance changed. Check the transfer again.');
    const balance = crossPlatform ? 0 : Number(player.diamonds);
    await tx`update saomd.players set diamonds=${balance}, token_sha256=${transfer.destination_credential_hash},
      transfer_platform=${transfer.destination_platform} where id=${player.id}`;
    const receipt = { transfer_id: input.transfer_id, player_id: player.id, player_code: player.player_code,
      diamonds: balance, diamonds_lost: crossPlatform ? Number(player.diamonds) : 0,
      platform: transfer.destination_platform };
    await tx`update saomd.device_transfers set completed_at=now(), receipt=${JSON.stringify(receipt)}::text::jsonb,
      packet=null, password_hash='', password_salt='' where player_id=${player.id}`;
    return receipt;
  });
}
