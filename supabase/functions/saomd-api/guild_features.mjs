import { GuildError } from './guild_repository.mjs';

const unitPrice = 50_000;
const dailyLimit = 10;
const defaultBackground = 5001;
const sources = {
  guild_shop: '0a192c85e32821452170df04f1ddeb84ee40b8b45b145bfcf01c0cb311304aaf',
  guild_background: '34dbc168541b83c3ca03c37529fc33e7ba8ef2f2497cb945bdccf795107501e3',
  guild_level: '9d8af49cf9ec1fe15006920fc30cb2a6f416329ca7093a1254c977fc59e21f6e',
};

async function memberGuild(db, player) {
  const [row] = await db`select g.id, g.background_id, g.building_points, g.activity_points, m.role
    from saomd.guild_members m join saomd.guilds g on g.id=m.guild_id
    where m.player_id=${player}`;
  if (!row) throw new GuildError(404, 'Guild unavailable');
  return row;
}

async function guildCatalog(db) {
  const rows = await db`select r.source_name, r.payload from saomd.master_records r
    join saomd.asset_sources s on s.name=r.source_name
    where (s.name='guild_shop' and s.source_sha256=${sources.guild_shop})
       or (s.name='guild_background' and s.source_sha256=${sources.guild_background})
       or (s.name='guild_level' and s.source_sha256=${sources.guild_level})`;
  const backgrounds = new Map(rows.filter(row => row.source_name === 'guild_background')
    .map(row => [row.payload.directory, row.payload.f001]));
  const offers = rows.filter(row => row.source_name === 'guild_shop').map(row => row.payload)
    .filter(offer => offer.f001 === 1 && backgrounds.has(offer.background_dir))
    .sort((a, b) => a.f009 - b.f009);
  const guildLevel = rows.find(row => row.source_name === 'guild_level' && row.payload.f000 === 1)?.payload;
  if (!backgrounds.has(defaultBackground) || !offers.length || !guildLevel)
    throw new GuildError(503, 'Guild catalog unavailable');
  return { offers, backgrounds, guildLevel };
}

function isOpen(offer, now) {
  return offer.release_date <= now && (!offer.expiration_date || now < offer.expiration_date);
}

async function guildClock(db) {
  const [time] = await db`select extract(epoch from now())::bigint as seconds,
    ((now() at time zone 'UTC') - interval '6 hours')::date::text as day`;
  return time;
}

async function dailyUnits(db, player, day) {
  const [total] = await db`select coalesce(sum(units),0)::int as units
    from saomd.guild_investment_receipts where player_id=${player} and investment_day=${day}::date`;
  return total.units;
}

async function guildStock(db, guild, catalog, now) {
  const unlocks = await db`select background_id, level from saomd.guild_background_unlocks
    where guild_id=${guild}`;
  const investments = await db`select offer_id, col from saomd.guild_investments where guild_id=${guild}`;
  const levels = new Map(unlocks.map(row => [row.background_id, row.level]));
  levels.set(defaultBackground, 1);
  for (const offer of catalog.offers) {
    if (offer.f008 === 0 && isOpen(offer, now)) levels.set(offer.background_dir, 1);
  }
  return { levels, invested: new Map(investments.map(row => [row.offer_id, row.col])) };
}

export async function guildHomeFeatures(db, player) {
  const guild = await memberGuild(db, player);
  const catalog = await guildCatalog(db);
  const { seconds } = await guildClock(db);
  const { levels, invested } = await guildStock(db, guild.id, catalog, seconds);
  const directory = levels.has(guild.background_id) ? guild.background_id : defaultBackground;
  const background = { master_guild_background_id: directory, level: levels.get(directory) };
  const level = catalog.guildLevel.f000 + Math.floor(guild.activity_points / 20);
  return { guild_background: background, guild_background_img: background,
    guild_build_point: guild.building_points, level,
    max_member_amount: catalog.guildLevel.f003, point: guild.activity_points,
    next_level_guild_point: level < 10 ? level * 20 : 0,
    col: [...invested.values()].reduce((sum, value) => sum + value, 0) };
}

export async function guildShop(db, player) {
  const guild = await memberGuild(db, player);
  const { seconds, day } = await guildClock(db);
  const catalog = await guildCatalog(db);
  const { levels, invested } = await guildStock(db, guild.id, catalog, seconds);
  const items = catalog.offers.filter(offer => isOpen(offer, seconds)).map(offer => ({
    id: offer.id, type: offer.f001, price: offer.f008, unit_price: unitPrice,
    investment_amount: invested.get(offer.id) ?? 0, priority: offer.f009,
    end_time: offer.expiration_date, is_purchased: Number(levels.has(offer.background_dir)),
    item: { id: offer.background_dir, name: offer.name,
      master_passive_skill_id: catalog.backgrounds.get(offer.background_dir)[0].passive },
  }));
  return { data: { items, today_investment_count: await dailyUnits(db, player, day),
    daily_investment_count_max: dailyLimit } };
}

export async function guildBackgrounds(db, player) {
  const guild = await memberGuild(db, player);
  const { seconds } = await guildClock(db);
  const catalog = await guildCatalog(db);
  const { levels, invested } = await guildStock(db, guild.id, catalog, seconds);
  const visibleOffers = catalog.offers.filter(offer =>
    isOpen(offer, seconds) || levels.has(offer.background_dir));
  const active = levels.has(guild.background_id) ? guild.background_id : defaultBackground;
  const row = (id, col) => ({ master_guild_background_id: id, setting_master_background_id: id,
    level: levels.get(id) ?? 1, investment_amount: col,
    is_setting: Number(id === active), is_purchased: Number(levels.has(id)) });
  return { data: [row(defaultBackground, 0), ...visibleOffers.map(offer =>
    row(offer.background_dir, invested.get(offer.id) ?? 0))] };
}

export async function lockGuildForMember(tx, player) {
  await tx`select id from saomd.players where id=${player} for update`;
  const guild = await memberGuild(tx, player);
  const [locked] = await tx`select background_id, building_points from saomd.guilds
    where id=${guild.id} for update`;
  const membership = await memberGuild(tx, player);
  if (!locked || membership.id !== guild.id) throw new GuildError(409, 'Guild membership changed');
  return { ...membership, ...locked };
}

export async function investGuildCol(db, player, offerId, units, goldBefore, requestKey) {
  return db.begin(async tx => {
    const guild = await lockGuildForMember(tx, player);
    const [previous] = await tx`select * from saomd.guild_investment_receipts
      where player_id=${player} and request_key=${requestKey}`;
    const [wallet] = await tx`select gold from saomd.gameplay_wallets where player_id=${player}`;
    const gold = wallet ? Number(wallet.gold) : null;
    if (previous) {
      if (previous.guild_id !== guild.id || previous.offer_id !== offerId || previous.units !== units ||
          previous.gold_before !== goldBefore || previous.gold_after !== gold)
        throw new GuildError(409, 'Investment receipt has changed');
      return { data: { is_purchased: Number(previous.purchased) }, wallet_gold: gold };
    }
    const [pending] = await tx`select (exists(select 1 from saomd.gameplay_receipts
      where player_id=${player} and acknowledged_at is null) or exists(select 1 from saomd.weapon_scout_draws
      where player_id=${player} and acknowledged_at is null)) as active`;
    if (pending.active) throw new GuildError(409, 'Complete your pending reward first');
    if (gold === null || gold !== goldBefore) throw new GuildError(409, 'Col balance changed');
    const { seconds, day } = await guildClock(tx);
    const catalog = await guildCatalog(tx);
    const offer = catalog.offers.find(item => item.id === offerId && isOpen(item, seconds));
    if (!offer || !offer.f008) throw new GuildError(404, 'Guild offer unavailable');
    const { levels, invested } = await guildStock(tx, guild.id, catalog, seconds);
    if (levels.has(offer.background_dir)) throw new GuildError(409, 'Background is already unlocked');
    if (await dailyUnits(tx, player, day) + units > dailyLimit)
      throw new GuildError(409, 'Daily investment limit reached');
    const cost = units * unitPrice;
    if (gold < cost) throw new GuildError(409, 'Insufficient Col');
    const amount = (invested.get(offerId) ?? 0) + cost;
    if (amount > offer.f008) throw new GuildError(409, 'Investment exceeds the remaining amount');
    const purchased = amount === offer.f008;
    await tx`insert into saomd.guild_investments(guild_id,offer_id,col) values(${guild.id},${offerId},${amount})
      on conflict (guild_id,offer_id) do update set col=excluded.col`;
    if (purchased) await tx`insert into saomd.guild_background_unlocks(guild_id,background_id)
      values(${guild.id},${offer.background_dir})`;
    const after = gold - cost;
    await tx`update saomd.gameplay_wallets set gold=${after},updated_at=now() where player_id=${player}`;
    await tx`insert into saomd.guild_investment_receipts(player_id,request_key,guild_id,offer_id,units,
      investment_day,gold_before,gold_after,purchased)
      values(${player},${requestKey},${guild.id},${offerId},${units},${day}::date,${gold},${after},${purchased})`;
    return { data: { is_purchased: Number(purchased) }, wallet_gold: after };
  });
}

export async function setGuildBackground(db, player, id, level) {
  return db.begin(async tx => {
    const guild = await lockGuildForMember(tx, player);
    if (guild.role === 'member') throw new GuildError(403, 'Guild officer required');
    const catalog = await guildCatalog(tx);
    const { seconds } = await guildClock(tx);
    const { levels } = await guildStock(tx, guild.id, catalog, seconds);
    if (levels.get(id) !== level) throw new GuildError(409, 'Background is not unlocked at this level');
    await tx`update saomd.guilds set background_id=${id} where id=${guild.id}`;
    return {};
  });
}

export async function upgradeGuildBackground(db, player, id, level) {
  return db.begin(async tx => {
    const guild = await lockGuildForMember(tx, player);
    if (guild.role === 'member') throw new GuildError(403, 'Guild officer required');
    const catalog = await guildCatalog(tx);
    const { seconds } = await guildClock(tx);
    const { levels } = await guildStock(tx, guild.id, catalog, seconds);
    const current = levels.get(id);
    const rows = catalog.backgrounds.get(id);
    const cost = rows?.find(row => row.f001 === level - 1)?.f006;
    if (!current || !rows?.some(row => row.f001 === level) || !Number.isSafeInteger(cost) || cost < 1)
      throw new GuildError(409, 'Background upgrade unavailable');
    // A repeat of an already-applied level is a read of the saved result.
    if (current === level) return { guild_build_point: guild.building_points };
    if (level !== current + 1) throw new GuildError(409, 'Background level changed');
    if (guild.building_points < cost) throw new GuildError(409, 'Insufficient Building Points');
    const remaining = guild.building_points - cost;
    await tx`update saomd.guild_background_unlocks set level=${level}
      where guild_id=${guild.id} and background_id=${id}`;
    await tx`update saomd.guilds set building_points=${remaining} where id=${guild.id}`;
    return { guild_build_point: remaining };
  });
}
