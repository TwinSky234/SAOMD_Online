import {activePack, itemBalance, itemScoutEnabled, MedalScoutError, reservedBanner} from './repository.mjs';
import {randomTicket} from './sword_dance.mjs';
import {validScoutEvent} from './scout_context.mjs';

export const materialTicketScope = 'registered-material-ticket-scout';
export const firstMaterialTicketBuild = 61105;
const maxInt = 2147483647;
const reason = 3001; // Native Gift Box event reward label.
const whole = (value, min) => Number.isSafeInteger(value) && value >= min && value <= maxInt;
const need = (condition, message) => { if (!condition) throw new MedalScoutError(message); };
const item = (reward_id, weight) => ({reward_type:1, reward_id, amount:1, weight});
const gear = (reward_id, rarity, weight) => ({reward_type:2, reward_id, amount:1, rarity, weight});
const col = (amount, weight) => ({reward_type:4, reward_id:0, amount, weight});
const medallions = weight => [12001,12002,12003,12004,12005,12006,12007].map(id => item(id, weight));

// The original posters establish reward types, but not odds or stack sizes.
// Use depicted rewards with positively identified original item/equipment masters.
const idolBasic = [item(12050,2500),col(1000,1500),item(3001,1100),...medallions(700)];
// All ten Idol weapons and both Tales weapons match the poster silhouettes
// and colours of the original native equipment thumbnails.
const idolPlus = [
  ...[1100514,1300254,1600214,1500324,1400344,1100414,1500334,1700234,1300124,1200074]
    .map(id => gear(id,4,400)),
  item(12050,2500),...medallions(500),
];
const talesPlus = [gear(1101464,4,1200),gear(1900254,4,1200),item(12058,2000),...medallions(800)];
const classicBasic = [gear(1100752,2,2000),item(12050,1800),item(8008,900),col(1000,1100),...medallions(600)];
const classicPlus = [gear(1100754,4,1200),item(12050,2500),...medallions(900)];
const upgradeBasic = upgrade => [
  gear(1100752,2,900),item(12050,1300),item(8008,700),col(1000,1000),
  item(11001,2000),item(upgrade,600),...medallions(500),
];
const upgradePlus = upgrades => [
  gear(1100754,4,1300),item(12050,1300),item(11001,3000),...upgrades,...medallions(400),
];
const silverBasic = upgradeBasic(20002);
const silverPlus = upgradePlus([item(20002,1600)]);
const goldBasic = upgradeBasic(21001);
const goldPlus = upgradePlus([item(21001,1400),item(20002,200)]);

function tier(currency, poster, pool) {
  return {id:1700000000+currency,banner:`material-ticket-scout-${currency}`,currency,
    artwork:`${poster}_event_top.png`,cost:1,pool};
}
const pair = (currency, poster, basic, plus) => [
  tier(currency,poster,basic),tier(currency+1,poster+1,plus),
];
export const materialTicketRules = [
  tier(60031,130011,idolBasic),
  tier(60032,130014,idolPlus),
  ...pair(60041,130021,classicBasic,classicPlus),  // Summer
  ...pair(60051,130031,classicBasic,classicPlus),  // Countdown 1
  ...pair(60061,130041,classicBasic,classicPlus),  // Anniversary 1
  ...pair(60101,130051,classicBasic,classicPlus),  // Global 1
  ...pair(60141,130061,silverBasic,silverPlus),    // Premium Live
  ...pair(60181,130071,silverBasic,silverPlus),    // Countdown 2
  tier(60192,130082,talesPlus),
  ...pair(60201,130091,silverBasic,silverPlus),    // Anniversary 2
  ...pair(60601,130101,silverBasic,goldPlus),      // Global 2
  ...pair(60901,130111,silverBasic,goldPlus),      // Sleeping Together
  ...pair(61301,130121,goldBasic,goldPlus),        // Countdown 3
  ...pair(61401,130131,goldBasic,goldPlus),        // Anniversary 3
  ...pair(61801,130141,goldBasic,goldPlus),        // Global 3
  ...pair(62201,130151,goldBasic,goldPlus),        // Easter
  ...pair(68003,130161,goldBasic,goldPlus),        // Shared 4th Anniversary / 4th Global
];

export function parseMaterialTicketRequest(body) {
  const {banner_id,revision,expected_items,request_key} = body ?? {};
  need(body && Object.keys(body).sort().join(',') === 'banner_id,expected_items,request_key,revision' &&
    whole(banner_id,1) && whole(revision,1) && whole(expected_items,0) &&
    typeof request_key === 'string' &&
    /^material_scout_[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/.test(request_key),
    'Invalid Material Ticket Scout request');
  return {banner_id,revision,expected_items,request_key};
}

export function pickMaterialTicketReward(pool, ticket) {
  need(Number.isInteger(ticket) && ticket >= 0 && ticket < 10000 &&
    pool.reduce((sum, reward) => sum + reward.weight, 0) === 10000, 'Material Scout pool unavailable');
  for (const reward of pool) {
    if (ticket < reward.weight) return reward;
    ticket -= reward.weight;
  }
  throw new MedalScoutError('Material Scout pool unavailable');
}

function requireMaterialEvent(build, eventID) {
  need(build >= firstMaterialTicketBuild && validScoutEvent(eventID), 'Material Ticket Scout requires a supported event and client');
}

async function eligibleCurrencies(tx, eventID, ids) {
  const rows = await tx`with original_event_rewards as (
    select award->>'reward_group_id' as group_id
    from saomd.master_records source join saomd.asset_sources a on a.name=source.source_name
    cross join lateral jsonb_array_elements(coalesce(source.payload->'points',source.payload->'rewards')) award
    where source.record_key=${String(eventID)} and source.collection='items'
      and ((source.source_name='event_point_reward' and a.source_sha256='fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34')
        or (source.source_name='event_ranking_reward' and a.source_sha256='192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'))
  )
  select distinct (entry->>'reward_id')::integer currency
  from original_event_rewards e join saomd.master_records m on m.payload->>'group_id'=e.group_id
  join saomd.asset_sources a on a.name=m.source_name
  cross join lateral jsonb_array_elements(m.payload->'contents') entry
  where m.source_name='reward_content' and m.collection='items'
    and a.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
    and entry->>'reward_type'='1' and entry->>'reward_id'=any(${ids.map(String)}::text[])`;
  return new Set(rows.map(row => row.currency));
}

async function enrichMaterialLanes(tx, rules) {
  const materials = [...new Set(rules.flatMap(rule => [rule.currency,...rule.pool.filter(r => r.reward_type === 1).map(r => r.reward_id)]))];
  const equipment = [...new Set(rules.flatMap(rule => rule.pool.filter(r => r.reward_type === 2).map(r => r.reward_id)))];
  const rows = await tx`select
    case when m.source_name='item' then 1 else 2 end as reward_type,
    case when m.source_name='item' then (m.payload->>'master_item_id')::integer else (m.payload->>'id')::integer end as id,
    m.payload->>'name' as name, m.payload->>'item_type' as item_type,
    (m.payload->>'rarity')::integer as rarity,(m.payload->>'category')::integer as category
  from saomd.master_records m join saomd.asset_sources a on a.name=m.source_name
  where (m.source_name='item' and m.collection='items'
      and a.source_sha256='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'
      and m.payload->>'master_item_id'=any(${materials.map(String)}::text[]))
    or (m.source_name='equipment' and m.collection='equipments'
      and a.source_sha256='749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
      and m.payload->>'id'=any(${equipment.map(String)}::text[]))`;
  const byId = new Map(rows.map(row => [`${row.reward_type}:${row.id}`,row]));
  return rules.flatMap(rule => {
    const currency = byId.get(`1:${rule.currency}`);
    if (!currency?.name || !['21','22'].includes(currency.item_type)) return [];
    const pool = rule.pool.map(({rarity,...reward}) => {
      if (reward.reward_type === 4) return {...reward,name:'Col'};
      const master = byId.get(`${reward.reward_type}:${reward.reward_id}`);
      if (!master?.name || (reward.reward_type === 2 && (rarity !== master.rarity || master.category !== 1))) return null;
      return {...reward,name:master.name};
    });
    if (!pool.every(Boolean) || pool.reduce((sum,reward) => sum + reward.weight,0) !== 10000) return [];
    return [{...rule,pool,currencyName:currency.name}];
  });
}

const materialPackID = eventID => `material-ticket-scout-event-${eventID}`;

export async function readMaterialTicketScouts(sql, player, build, eventID) {
  requireMaterialEvent(build,eventID);
  return sql.begin(async tx => {
    const catalog = {scope:materialTicketScope,player_id:player,event_id:eventID,banners:[]};
    if (!await itemScoutEnabled(tx,player)) return catalog;
    const pack = await activePack(tx,build,materialPackID(eventID),eventID);
    if (!pack) return catalog;
    const ids = await eligibleCurrencies(tx,eventID,materialTicketRules.map(rule => rule.currency));
    const rules = materialTicketRules.filter(rule => ids.has(rule.currency));
    if (!rules.length) return catalog;
    for (const rule of await enrichMaterialLanes(tx,rules)) {
      if (!await reservedBanner(tx,rule.banner)) continue;
      catalog.banners.push({
        id:rule.id,item_id:rule.currency,item_balance:await itemBalance(tx,player,rule.currency),
        revision:pack.revision,cost:rule.cost,name:`${rule.currencyName} Scout`,currency_name:rule.currencyName,
        artwork:rule.artwork,starts_at:pack.starts_at,expires_at:pack.ends_at,approximate_odds:true,pool:rule.pool,
      });
    }
    return catalog;
  });
}

export async function drawMaterialTicketScout(sql, player, build, eventID, request, ticket = randomTicket) {
  requireMaterialEvent(build,eventID);
  const {banner_id,revision,expected_items,request_key} = parseMaterialTicketRequest(request);
  const rule = materialTicketRules.find(row => row.id === banner_id);
  need(rule,'Unknown Material Ticket Scout');
  return sql.begin(async tx => {
    const [owner] = await tx`select id from saomd.players where id=${player} and player_code is not null for update`;
    need(owner,'Registered account required');
    const [prior] = await tx`select banner_id,response from saomd.draws where player_id=${player} and request_key=${request_key}`;
    if (prior) {
      const receipt = prior.response;
      need(prior.banner_id === rule.banner && receipt.scope === materialTicketScope &&
        receipt.event_id === eventID && receipt.revision === revision && receipt.items_before === expected_items,
        'Scout request key already used');
      return receipt;
    }
    need(await itemScoutEnabled(tx,player),'Item Scout is disabled for this player');
    const pack = await activePack(tx,build,materialPackID(eventID),eventID);
    need(pack?.revision === revision,'Scout has rotated');
    need(await reservedBanner(tx,rule.banner),'Scout is unavailable');
    need((await eligibleCurrencies(tx,eventID,[rule.currency])).has(rule.currency),'Ticket does not belong to this event');
    const [verified] = await enrichMaterialLanes(tx,[rule]);
    need(verified,'Material Scout pool unavailable');
    need(expected_items >= rule.cost,'Insufficient Scout tickets');
    const [debit] = await tx`update saomd.item_inventory set amount=amount-${rule.cost},updated_at=now()
      where player_id=${player} and item_id=${rule.currency} and amount=${expected_items} returning amount`;
    need(debit,'Scout ticket balance changed');
    const {reward_type,reward_id,amount,name} = pickMaterialTicketReward(verified.pool,ticket());
    const [gift] = await tx`insert into saomd.gifts (player_id,source_key,reason_id,reward_type,reward_id,amount)
      values (${player},${request_key},${reason},${reward_type},${reward_id},${amount}) returning id`;
    const draw_id = crypto.randomUUID();
    const receipt = {scope:materialTicketScope,player_id:player,event_id:eventID,request_key,draw_id,
      banner_id,revision,item_id:rule.currency,items_before:expected_items,items_after:debit.amount,cost:rule.cost,
      result:{reward_type,reward_id,amount,name,gift_id:gift.id}};
    await tx`insert into saomd.draws(id,player_id,request_key,banner_id,pull_count,cost,response)
      values (${draw_id},${player},${request_key},${rule.banner},1,0,${tx.json(receipt)})`;
    return receipt;
  });
}
