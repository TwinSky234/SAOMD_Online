import {integer, need} from './contract.mjs';

const scoreMaster = 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
const eventMaster = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const chaosDrakeEvent = 412301;
const regularMarketBuild = 61099;
const slug = (value) => typeof value === 'string' && /^[a-z0-9][a-z0-9-]{0,119}$/.test(value);
const validEvent = (value) => integer(value, 1, 2147483647);

function validateRequest(input) {
 need(input && Object.keys(input).sort().join(',') === 'event_id,offer_id,pack_id,revision' &&
  validEvent(input.event_id) && slug(input.offer_id) && slug(input.pack_id) &&
  integer(input.revision, 1), 'Invalid EP exchange selection');
 return input;
}

export async function readRankingEpExchange(store, player, event, build) {
 need(validEvent(event) && integer(build, 1, 99999999), 'Invalid EP exchange event');
 return store.transaction(async (tx) => {
  const window = await tx.activeWindow(event, build);
  if (!window) return {scope:'ranking-ep-exchange', player_id:player, event_id:event, window:null, offers:[]};
  const offers = await tx.offers(player, window);
  const balance = await tx.balance(player, window);
  const {pack_id, revision, ends_at_unix} = window;
  return {scope:'ranking-ep-exchange', player_id:player, event_id:event,
   window:{pack_id, revision, ends_at_unix, ...(window.kind === 'event' ? {market_kind:'event'} : {})},
   ...balance, offers};
 });
}

export async function redeemRankingEpExchange(store, player, build, input) {
 const request = validateRequest(input);
 need(integer(build, 1, 99999999), 'Invalid EP exchange build');
 return store.transaction(async (tx) => {
  await tx.lockRegisteredPlayer(player);
  const prior = await tx.previousClaim(player, request);
  if (prior) {
   need(prior.event_id === request.event_id && prior.pack_id === request.pack_id &&
    prior.revision === request.revision && prior.offer_id === request.offer_id, 'EP offer belongs to another event or season');
   return {...prior, replayed:true};
  }
  const window = await tx.activeWindow(request.event_id, build);
  need(window?.pack_id === request.pack_id && window.revision === request.revision,
   'EP exchange season expired');
  const offer = await tx.lockedOffer(window, request.offer_id, request.event_id, build);
  need(offer, 'EP exchange offer unavailable');
  const balance = await tx.balance(player, window);
  need(balance.available_ep >= offer.cost_ep, 'Not enough event points');
  const claim = {...request, scope:'ranking-ep-exchange-claim', player_id:player,
   spent_ep:offer.cost_ep, gift:{item_id:offer.item_id, amount:offer.amount},
   earned_ep:balance.earned_ep, granted_ep:balance.granted_ep, available_ep:balance.available_ep-offer.cost_ep};
  await tx.saveClaim(player, window, offer, claim);
  await tx.queueGift(player, window, offer);
  return {...claim, replayed:false};
 });
}

// Redemptions write a separate per-season ledger. The cumulative earned EP
// backing rankings, milestone rewards and story gates is never debited.
export function rankingEpExchangeStore(sql) {
 return {transaction: (fn) => sql.begin((tx) => fn({
  async lockRegisteredPlayer(player) {
   const [row] = await tx`select id from saomd.players where id=${player} and player_code is not null for update`;
   need(row, 'Registered account required');
  },
  async activeWindow(event, build) {
   if (event === chaosDrakeEvent && build < regularMarketBuild) return;
   const [row] = await tx`with latest as (
    select distinct on (id) id, revision from saomd.ios_content_packs
     where original_content_id=${event} and kind in ('event','ranking') order by id, revision desc
   ), current_window as (
    select p.id as pack_id, p.revision, p.kind, p.starts_at, p.ends_at
      from latest l join saomd.ios_content_packs p using (id, revision)
     where p.status='published' and p.enabled and p.dependencies_verified
      and ${build} between p.min_client_build and p.max_client_build
      and p.starts_at<=statement_timestamp()
      and (
       (p.kind='ranking' and p.source_sha256=${scoreMaster} and p.original_content_id<>${chaosDrakeEvent})
       or (p.kind='event' and ${build} >= ${regularMarketBuild} and p.source_sha256=${eventMaster}
        and p.id ~ '^[a-z0-9][a-z0-9-]{0,95}$'
        and exists (select 1 from saomd.verified_event_ep_exchange_offers o
          where (o.pack_id,o.revision)=(p.id,p.revision) and o.native_reward_group_id is not null)
        and exists (select 1 from saomd.verified_event_ep_exchange_quest_rates r
          where (r.pack_id,r.revision)=(p.id,p.revision))
       )
      )
     order by p.starts_at desc,p.id limit 1
   )
   select pack_id, revision, kind, floor(extract(epoch from ends_at))::bigint as ends_at_unix
    from current_window where ends_at>statement_timestamp()`;
   return row;
  },
  async offers(player, window) {
   const regular = window.kind === 'event';
   const rows = await tx`select o.offer_id,o.label,o.cost_ep,o.item_id,o.amount, c.offer_id is not null as redeemed,
      v.native_offer_id,v.native_reward_group_id
    from saomd.ranking_ep_exchange_offers o left join saomd.ranking_ep_exchange_claims c
      on (c.pack_id,c.revision,c.offer_id,c.player_id)=(o.pack_id,o.revision,o.offer_id,${player})
    left join saomd.verified_event_ep_exchange_offers v
      on ${regular}::boolean and (v.pack_id,v.revision,v.offer_id)=(o.pack_id,o.revision,o.offer_id)
    where (o.pack_id,o.revision)=(${window.pack_id},${window.revision}) and o.enabled
     and (not ${regular}::boolean or v.offer_id is not null)
    order by o.offer_id limit 20`;
   return regular ? rows : rows.map(({native_offer_id, native_reward_group_id, ...row}) => row);
  },
  async lockedOffer(window, offerId, event, build) {
   const [offer] = await tx`select o.* from saomd.ranking_ep_exchange_offers o
     join saomd.ios_content_packs p on (p.id,p.revision)=(o.pack_id,o.revision)
     where (o.pack_id,o.revision,o.offer_id)=(${window.pack_id},${window.revision},${offerId})
       and o.enabled and p.status='published' and p.enabled and p.dependencies_verified
       and p.original_content_id=${event} and ${build} between p.min_client_build and p.max_client_build
       and p.starts_at<=clock_timestamp() and p.ends_at>clock_timestamp()
       and (p.kind<>'event' or exists (select 1 from saomd.verified_event_ep_exchange_offers v
        where (v.pack_id,v.revision,v.offer_id)=(o.pack_id,o.revision,o.offer_id)))
       and not exists (select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
     for share of o,p`;
   return offer;
  },
  async balance(player, window) {
   // Regular events earn configured points from settled runs. Ranking EP
   // remains based on the ranking attempts ledger.
   const [points] = await tx`select
    case when ${window.kind === 'event'}::boolean then (
     select coalesce(sum(r.points),0)
     from saomd.verified_event_ep_exchange_quest_rates r
     join saomd.ios_content_packs p on (p.id,p.revision)=(r.pack_id,r.revision)
     join saomd.quest_rank_runs q on q.player_id=${player} and (q.quest_id,q.difficulty)=(r.quest_id,r.difficulty)
     join saomd.gameplay_receipts g on (g.player_id,g.request_key)=(q.player_id,q.run_id)
     where (r.pack_id,r.revision)=(${window.pack_id},${window.revision})
      and q.receipt#>>'{identity,outcome}'='success'
      and q.started_at>=p.starts_at and q.completed_at<p.ends_at
      and g.operation='quest' and g.receipt->>'scope'='registered-gameplay-reply'
      and g.acknowledged_at>=q.completed_at and g.acknowledged_at<p.ends_at
    ) else (
     select coalesce(sum(event_points),0) from saomd.ranking_event_attempts
      where (player_id,pack_id,revision)=(${player},${window.pack_id},${window.revision})
    ) end as earned_ep,
    (select coalesce(sum(spent_ep),0) from saomd.ranking_ep_exchange_claims
     where (player_id,pack_id,revision)=(${player},${window.pack_id},${window.revision})) as spent_ep,
    (select coalesce(sum(granted_ep),0) from saomd.ranking_ep_exchange_test_credits
     where (player_id,pack_id,revision)=(${player},${window.pack_id},${window.revision})) as granted_ep`;
   const available = Math.max(0, points.earned_ep - points.spent_ep + points.granted_ep);
   need(Number.isSafeInteger(available), 'EP exchange balance range');
   return {...points, available_ep:available};
  },
  async previousClaim(player, request) {
   const [row] = await tx`select receipt from saomd.ranking_ep_exchange_claims
    where (player_id,pack_id,revision,offer_id)=(${player},${request.pack_id},${request.revision},${request.offer_id})`;
   return row?.receipt;
  },
  async saveClaim(player, window, offer, claim) {
   await tx`insert into saomd.ranking_ep_exchange_claims(player_id,pack_id,revision,offer_id,spent_ep,receipt)
    values(${player},${window.pack_id},${window.revision},${offer.offer_id},${offer.cost_ep},${tx.json(claim)})`;
  },
  async queueGift(player, window, offer) {
   const sourceKey = `ranking-ep-exchange:${window.pack_id}:${window.revision}:${offer.offer_id}`;
   await tx`insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
    values(${player},${sourceKey},3001,1,${offer.item_id},${offer.amount})`;
  }
 }))};
}
