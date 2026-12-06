import {GAMEPLAY_POLICY} from '../_shared/gameplay_economy.mjs';
import {integer, need, validateWitness} from './contract.mjs';

export const minimumWeaponCrystalBuild = 61099;
export const minimumWeaponCrystalScoutBuild = 61107;
export const beginnersWeaponCrystal = Object.freeze({
 item:30085, offer:'beginners-support-dojo-weapon-crystal', mode:'selectable', cost:10,
 previewPack:'preview-61106-dojo',
});
export const areaWeaponCrystal = Object.freeze({
 item:30080, offer:'area-clearing-weapon-crystal', mode:'weighted-random', cost:5,
 previewPack:'preview-61106-area',
});
const title = (text, max) => typeof text === 'string' && text.trim() !== '' && text.length <= max;

export function verifiedWeaponCrystalOffer(offer, item, candidates) {
 if (!item || item.master_item_id !== offer.item_id || item.item_type !== 26 || !title(offer.title, 120) ||
     !integer(offer.cost, 1, 1000) || !candidates.length || candidates.length > 128) return null;
 const currency = `${item.name ?? ''} ${item.description ?? ''}`;
 if (!/\bweapon\b/i.test(currency) || !/\b(?:record crystal|r\.\s*crystal)\b/i.test(currency)) return null;
 // The original Dojo and Area Clearing posters describe the two modes more
 // precisely than the currency names do.
 const pinned = [beginnersWeaponCrystal,areaWeaponCrystal].find(row => row.item === offer.item_id);
 if (pinned && (offer.offer_id !== pinned.offer || offer.mode !== pinned.mode || offer.cost !== pinned.cost)) return null;
 const selectable = pinned ? pinned.mode === 'selectable' : /\b(?:selectable|selection)\b/i.test(currency);
 const expectedMode = selectable ? 'selectable' : 'weighted-random';
 if (offer.mode !== expectedMode) return null;
 const ids = new Set();
 const choices = [];
 for (const {equipment, weight} of candidates) {
  if (!equipment || equipment.category !== 1 || equipment.rarity !== 4 || !title(equipment.name, 120) ||
      !integer(equipment.id, 1) || ids.has(equipment.id) ||
      !integer(weight, selectable ? 0 : 1, selectable ? 0 : 1000000)) return null;
  ids.add(equipment.id);
  choices.push({master_equipment_id:equipment.id, label:equipment.name, weight});
 }
 return {offer_id:offer.offer_id, title:offer.title, item_id:offer.item_id, cost:offer.cost, mode:offer.mode, choices};
}

async function readWeaponCrystalCatalog(tx, player, event, build) {
 const window = await tx.weaponCrystalWindow(event, build, player) ?? null;
 const offers = window
  ? (await tx.weaponCrystalOffers(player, window)).map(offer => ({
   ...offer, choices:offer.choices.map(({master_equipment_id, label}) => ({master_equipment_id, label}))
  })) : [];
 return {version:1, build:555, scope:'registered-event-weapon-crystals', player_id:player, event_id:event, window, offers};
}

export async function readEventWeaponCrystals(store, player, event, build) {
 need(integer(event, 1) && integer(build, minimumWeaponCrystalBuild, 99999999), 'Invalid Weapon Record Crystal event');
 return store.transaction(tx => readWeaponCrystalCatalog(tx, player, event, build));
}

const artworkKey = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,123}[.]png$/;
const artworkPath = /^([A-Za-z0-9_-]+\/)*[A-Za-z0-9][A-Za-z0-9_.-]*[.]png$/;
function scoutArtwork(row) {
 if (typeof row.key !== 'string' || !artworkKey.test(row.key) ||
     typeof row.path !== 'string' || row.path.length > 256 || !artworkPath.test(row.path) ||
     row.path.split('/').at(-1) !== row.key ||
     typeof row.sha256 !== 'string' || !/^[a-f0-9]{64}$/.test(row.sha256) ||
     !integer(row.bytes, 1, 4194304)) return null;
 const {key, path, sha256, bytes} = row;
 return {key, path, sha256, bytes};
}

export async function readWeaponCrystalScouts(store, player, build) {
 need(integer(build, minimumWeaponCrystalScoutBuild, 99999999), 'Invalid Weapon Record Crystal Scout build');
 return store.transaction(async tx => {
  const eventIDs = await tx.weaponCrystalEventIDs(player, build);
  need(eventIDs.length <= 32 && eventIDs.every(event => integer(event, 1)), 'Weapon Record Crystal Scout list is too large');
  const catalogs = [];
  for (const event of eventIDs) {
   const catalog = await readWeaponCrystalCatalog(tx, player, event, build);
   if (!catalog.offers.length) continue;
   const pins = await tx.weaponCrystalArtwork(catalog.window, catalog.offers.map(offer => offer.offer_id));
   const artwork = new Map(pins.map(row => [row.offer_id, scoutArtwork(row)]));
   const offers = catalog.offers.flatMap(offer => {
    const pin = artwork.get(offer.offer_id);
    return pin ? [{...offer, artwork:pin}] : [];
   });
   if (offers.length) catalogs.push({...catalog, offers});
  }
  return {version:1, build:555, scope:'registered-weapon-crystal-scouts', player_id:player, catalogs};
 });
}

function randomIndex(bound) {
 const limit = Math.floor(0x100000000 / bound) * bound;
 for (;;) {
  const value = crypto.getRandomValues(new Uint32Array(1))[0];
  if (value < limit) return value % bound;
 }
}

export function planWeaponCrystal(request, offer, savedMaxId, random = randomIndex) {
 const {before, selection} = request;
 need(before.equipment.length < before.capacity, 'Equipment storage is full');
 need(integer(savedMaxId), 'Invalid saved equipment identity');
 const id = Math.max(before.equipment.at(-1)?.id ?? 0, savedMaxId) + 1;
 need(integer(id, 1), 'Equipment identity range exhausted');
 const wallet = before.items.find(row => row.master_item_id === offer.item_id);
 need(wallet?.amount === offer.balance && offer.balance >= offer.cost, 'Not enough saved Weapon Record Crystals');
 let chosen;
 if (offer.mode === 'selectable') {
  chosen = offer.choices.find(row => row.master_equipment_id === selection.master_equipment_id);
  need(chosen, 'Invalid selected weapon');
 } else {
  need(offer.mode === 'weighted-random' && selection.master_equipment_id === 0, 'This Weapon Record Crystal purchase is random');
  const total = offer.choices.reduce((n, row) => n + row.weight, 0);
  need(integer(total, 1, 128000000), 'Invalid weapon purchase weights');
  let ticket = random(total);
  need(integer(ticket, 0, total - 1), 'Invalid weapon purchase roll');
  for (const candidate of offer.choices) {
   if (ticket < candidate.weight) {
    chosen = candidate;
    break;
   }
   ticket -= candidate.weight;
  }
  need(chosen, 'Weapon purchase could not be resolved');
 }
 const after = structuredClone(before);
 const remaining = wallet.amount - offer.cost;
 after.items = after.items.flatMap(row => row.master_item_id === offer.item_id
   ? remaining ? [{...row, amount:remaining}] : [] : [row]);
 after.equipment.push({id, master_equipment_id:chosen.master_equipment_id, level:1, favorite:false});
 validateWitness(after);
 return {before, after, awards:{weapon_crystal:{
  item_id:offer.item_id, cost:offer.cost, master_equipment_id:chosen.master_equipment_id, native_id:id
 }}, policy:GAMEPLAY_POLICY};
}
