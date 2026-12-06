import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import postgres from "npm:postgres@3.4.9";
import { noticeTheme } from "./notice-theme.ts";

const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, {
  prepare: false,
  max: 1,
  idle_timeout: 10,
  connect_timeout: 10,
  max_lifetime: 60,
  types: {
    bigint: {
      to: 20,
      from: [20],
      serialize: String,
      parse: (x: string) => {
        const n = Number(x);
        if (!Number.isSafeInteger(n)) throw new Error("Integer exceeds JSON range");
        return n;
      }
    }
  }
});

const esc = (v: unknown) => String(v ?? "")
  .replaceAll("&", "&amp;")
  .replaceAll("<", "&lt;")
  .replaceAll(">", "&gt;")
  .replaceAll('"', "&quot;")
  .replaceAll("'", "&#39;");

const fmt = (v: unknown) => {
  if (!v) return "";
  const d = new Date(String(v));
  return Number.isNaN(d.getTime()) ? "" : d.toLocaleString("en-SG", {
    timeZone: "Asia/Singapore",
    year: "numeric", month: "short", day: "2-digit",
    hour: "2-digit", minute: "2-digit", hour12: false
  });
};

async function fourthBoBSeasonStatus() {
  const [status] = await sql`select saomd.fourth_bob_is_open() as open,
    (select ends_at from saomd.fourth_bob_schedule where event_id=460401) as ends_at,
    (select closed_at from saomd.fourth_bob_finalization where event_id=460401) as closed_at`;
  if (status.closed_at) return `<p>Season closed ${esc(fmt(status.ends_at ?? status.closed_at))} SGT. Final prizes were sent to Gift Box.</p>`;
  if (!status.ends_at) return '<p>The current season is open.</p>';
  const end = `${esc(fmt(status.ends_at))} SGT`;
  return status.open
    ? `<p>Matchmaking closes ${end}. Final prizes are sent to Gift Box automatically after any remaining match results settle.</p>`
    : `<p>Matchmaking closed ${end}. Final prizes will be sent to Gift Box after the remaining match results are processed.</p>`;
}

async function activeEventDeadline(id: string) {
  // The public notice has no client build. Suppress an ambiguous deadline if
  // separately published windows for the same event overlap.
  const [window] = await sql`
    with latest as (
      select distinct on (id) id, revision, kind, original_content_id, starts_at, ends_at,
        status, enabled, dependencies_verified, source_sha256
      from saomd.ios_content_packs order by id, revision desc
    )
    select min(p.ends_at) as ends_at
    from latest p
    where p.original_content_id=${Number(id)} and p.status='published' and p.enabled and p.dependencies_verified
      and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
      and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision))
      and (p.kind='event' or (p.kind='ranking' and exists (
        select 1 from saomd.master_records e
        join saomd.master_records q on q.source_name='event_quest_score' and q.collection='items' and q.record_key=e.record_key
        join saomd.asset_sources source on source.name=q.source_name and source.source_sha256=p.source_sha256
        where e.source_name='event' and e.collection='items' and e.record_key=${id}
          and e.payload->>'is_ranking'='1' and e.payload->>'type' in ('3','6')
      )))
    having min(p.ends_at)=max(p.ends_at)
  `;
  return fmt(window?.ends_at);
}

async function activeWeaponCrystalPosters(id: string) {
  const rows = await sql`
    with active as (
      select p.id, p.revision
      from saomd.ios_content_packs p
      join saomd.master_records m on m.source_name='event' and m.collection='items' and m.record_key=${id}
      join saomd.asset_sources s on s.name=m.source_name and
        s.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
      where p.original_content_id=${Number(id)}
        and ((p.kind='event' and p.source_sha256=s.source_sha256) or
             (p.kind='ranking' and p.source_sha256='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'))
        and p.revision=(select max(newer.revision) from saomd.ios_content_packs newer where newer.id=p.id)
        and p.status='published' and p.enabled and p.dependencies_verified
        and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
        and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision))
      order by p.starts_at desc,p.id limit 1
    )
    select distinct on (a.archive_path) a.archive_path, a.sha256, o.title
    from active p
    join saomd.event_weapon_crystal_offers o on (o.pack_id,o.revision)=(p.id,p.revision) and o.enabled
    join saomd.scout_archive_urls a on (a.archive_path,a.sha256)=(o.poster_path,o.poster_sha256)
    where char_length(a.archive_path)<=256
    order by a.archive_path,o.offer_id limit 20
  `;
  return rows.map(row => {
    const url = new URL("https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/archive");
    url.searchParams.set("path", row.archive_path);
    url.searchParams.set("sha256", row.sha256);
    return `<img class="notice" src="${esc(url.href)}" alt="${esc(row.title)}">`;
  }).join("");
}

async function activeComebackWeaponCrystal() {
  const [row] = await sql`
    select p.starts_at,p.ends_at,o.cost,a.archive_path,a.sha256
    from saomd.ios_content_packs p
    join saomd.login_bonus_campaign_schedule s on s.campaign_id=p.original_content_id
      and (s.starts_at,s.ends_at)=(p.starts_at,p.ends_at) and s.enabled
    join saomd.event_weapon_crystal_offers o on (o.pack_id,o.revision)=(p.id,p.revision)
      and o.offer_id='comeback-selectable-weapon-crystal' and o.item_id=30041 and o.enabled
    join saomd.scout_archive_urls a on (a.archive_path,a.sha256)=(o.poster_path,o.poster_sha256)
    where p.id='comeback-weapon-crystal-190' and p.kind='scout' and p.original_content_id=190
      and p.source_sha256='f5106f7d342d02aab69df95cc8afcf83a7dff19a14f0f2d069fba4228f4f9054'
      and p.revision=(select max(newer.revision) from saomd.ios_content_packs newer where newer.id=p.id)
      and p.status='published' and p.enabled and p.dependencies_verified
      and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
    limit 1
  `;
  if (!row) return null;
  const poster = new URL("https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/archive");
  poster.searchParams.set("path", row.archive_path);
  poster.searchParams.set("sha256", row.sha256);
  return { ...row, poster: poster.href };
}

async function scheduledCrystalReruns(eventID: number | null = null) {
  const rows = await sql`
    select p.original_content_id::integer as event_id,p.starts_at,p.ends_at,o.title,a.archive_path,a.sha256
    from saomd.ios_content_packs p
    join saomd.event_weapon_crystal_offers o on (o.pack_id,o.revision)=(p.id,p.revision) and o.enabled
    join saomd.scout_archive_urls a on (a.archive_path,a.sha256)=(o.poster_path,o.poster_sha256)
    where (p.id,p.kind,p.original_content_id,o.offer_id,o.item_id) in (
      ('event-440401-20270104','event',440401,'area-clearing-weapon-crystal',30080),
      ('beginners-support-dojo-20270106','scout',905001,'beginners-support-dojo-weapon-crystal',30085))
      and (${eventID}::integer is null or p.original_content_id=${eventID})
      and p.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
      and p.status='published' and p.enabled and p.dependencies_verified and p.ends_at>statement_timestamp()
      and p.revision=(select max(newer.revision) from saomd.ios_content_packs newer where newer.id=p.id)
    order by p.starts_at,p.id
  `;
  return rows.map(row => {
    const poster = new URL("https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/archive");
    poster.searchParams.set("path", row.archive_path);
    poster.searchParams.set("sha256", row.sha256);
    return { ...row, poster: poster.href };
  });
}

const baseHeaders = {
  "cache-control": "no-store"
};

const archivedEventNotices = new Map<string, {title: string; date: string; body: string[]; source: string}>([
  ["702401", {
    title: "The guys are performing in Memory Defrag!",
    date: "2017-09-06",
    body: [
      "The original announcement introduced a special quest featuring Yoshitsugu Matsuoka and Nobunaga Shimazaki, the voices of Kirito and Eugeo, as bosses. The event opened on September 6, 2017 at 06:00 UTC.",
      "The Master missions awarded the 5-star CM Memorial Kirito. Memorial Medallions could drop on EX, Master and Master +1. The notice also listed Void and Water Medallion drops.",
      "The updated announcement reported that Kirito’s Sword Skill 3 invulnerability bug was fixed later that day.",
    ],
    source: "https://web.archive.org/web/20170920190529id_/https://api-defrag-ap.wrightflyer.net/webview/announcement-detail?id=702401&phone_type=2&lang=en",
  }],
]);

function archivedNotice(id: string) {
  const notice = archivedEventNotices.get(id);
  if (!notice) return "";
  return `<h2>${esc(notice.title)}</h2><h3>Archived Event Notice</h3>` +
    notice.body.map(paragraph => `<p>${esc(paragraph)}</p>`).join("") +
    `<p class="meta" data-archive-source="${esc(notice.source)}">Source: Original in-game notice preserved by the Wayback Machine.</p>`;
}

function html(body: string, status = 200, banner?: string) {
  const h = new Headers();
  h.set("content-type", "text/html; charset=utf-8");
  h.set("cache-control", "no-store");
  h.set("content-disposition", "inline");
  if (banner && /^images\/event\/[a-z0-9_/-]+\.png$/i.test(banner)) h.set("X-SAOMD-Event-Banner", banner);
  return new Response(
    new Blob([body], { type: "text/html; charset=utf-8" }),
    { status, headers: h }
  );
}
function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...baseHeaders,
      "content-type": "application/json; charset=utf-8",
      "access-control-allow-origin": "*"
    }
  });
}

const shell = (title: string, content: string) => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="format-detection" content="telephone=no">
<title>${esc(title)}</title>
<style>${noticeTheme}</style>
</head>
<body><main class="notice-page">${content}</main></body>
</html>`;

function detailPage(title: string, content: string, returnTo = "announcement") {
  return shell(title, `<article class="notice-detail"><h1>${esc(title)}</h1><div class="notice-detail-body">${content}</div></article>
    <a class="notice-back" href="${esc(returnTo)}">Back</a>`);
}

function noticeTabs(label: string, links: [string, string, boolean][], extraClass = "") {
  return `<nav class="notice-tabs ${extraClass}" aria-label="${label}">` + links.map(([href, title, active]) =>
    `<a href="${esc(href)}"${active ? ' aria-current="page"' : ""}>${esc(title)}</a>`
  ).join("") + "</nav>";
}

function noticeCard(href: string, title: string, date: string, category: string, period = "", image = "") {
  const badge = category === "maintenance" ? "maintenance" : category === "update" ? "update" : "info";
  return `<a class="notice-entry" href="${esc(href)}">
    <div class="notice-date"><span class="notice-badge ${badge}" role="img" aria-label="${badge}"></span><time datetime="${esc(date)}">${esc(date)}</time></div>
    <div class="notice-entry-body">${image ? `<img class="notice" src="${esc(image)}" alt="">` : ""}
    <h2>${esc(title)}</h2>${period ? `<p class="period">${esc(period)}</p>` : ""}</div>
  </a>`;
}

const postedDate = (value: string | Date) => new Date(value).toISOString().slice(0, 10);
const scheduledPeriod = (start: unknown, end: unknown) =>
  end ? `${fmt(start)} – ${fmt(end)} (SGT)` : `From ${fmt(start)} (SGT)`;

async function moreDebanNotice(id: string) {
  if (id !== "905601" && id !== "906301") return "";
  const [window] = await sql`
    select p.starts_at, p.ends_at
    from saomd.ios_content_packs p
    join saomd.master_records e on e.source_name='event' and e.collection='items' and e.record_key=${id}
    join saomd.asset_sources a on a.name=e.source_name and a.source_sha256=p.source_sha256
    join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
      and f.logical_path='en/'||(e.payload->>'banner_image')
    join saomd.event_rotation_art art on (art.logical_path,art.sha256,art.byte_size)=(f.logical_path,f.sha256,f.byte_size)
    where p.kind='event' and p.original_content_id=${Number(id)}
      and p.status='published' and p.enabled and p.dependencies_verified
      and p.ends_at>statement_timestamp()
      and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
    order by p.starts_at, p.id limit 1
  `;
  const period = window ? `<p class="period">${esc(scheduledPeriod(window.starts_at, window.ends_at))}</p>` : "";
  let questList = "";
  if (id === "905601") {
    const targets = await sql`
      select q.name from saomd.master_records m
      join saomd.asset_sources a on a.name=m.source_name
        and a.source_sha256='0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a'
      join saomd.quests q on q.source_name='quest' and q.id=case
        when m.payload->>'clear_conditions'~'^[0-9]{7}$' then (m.payload->>'clear_conditions')::bigint end
      where m.source_name='mission' and m.collection='missions' and m.payload->>'category'='6004'
        and m.payload->>'master_mission_id' between '905601' and '905620'
      order by m.payload->>'master_mission_id'
    `;
    if (targets.length === 20) questList = '<details><summary>April Mission target quests</summary><ol>' +
      targets.map(target => `<li>${esc(target.name)}</li>`).join("") + '</ol></details>';
  }
  const earning = id === "905601"
    ? '<p>Clear the target quest for each timed mission during the event. Any party can qualify, and earlier clears do not count. Each mission awards one 2020 Record Crystal.</p>' +
      '<p>The archived data preserves the target quests and rewards. The fresh-clear rule was reconstructed because the original Lisbeth and Silica intruder encounters were unavailable.</p>'
    : '<p>Clear the first four stages of Special Lesson Event to earn 10 MORE DEBAN Record Crystals 2021, enough for one draw.</p>' +
      '<p>Earn additional crystals by defeating Lisbeth and Silica in Radiance of Electric Machinery and Blissful School Days ~Interlude~ during the event.</p>';
  const category = id === "905601" ? "April Mission" : "April Fool’s Day Special Missions 2021";
  return period + '<h2>How to earn Record Crystals</h2>' + earning + questList +
    `<p>In Town, open <strong>Mission → Event</strong> and find ${esc(category)}. Claim completed missions before the event ends.</p>` +
    '<p>To use them, open this event from <strong>Extra Quest → Details → Event Scouts</strong>. Choose Lisbeth or Silica. Each draw costs 10 of that year’s Record Crystals.</p>';
}

function noticeBody(text: string) {
  return text.trim().split(/\r?\n(?:[^\S\r\n]*\r?\n)+/).map(section => {
    const [first, ...rest] = section.split(/\r?\n/);
    if (/^[\p{L}][^:<>]{0,59}:$/u.test(first.trim())) {
      const heading = `<h3>${esc(first.trim().slice(0, -1))}</h3>`;
      return heading + (rest.length ? `<p class="notice-copy">${esc(rest.join("\n"))}</p>` : "");
    }
    return `<p class="notice-copy">${esc(section)}</p>`;
  }).join("");
}

async function activeNotices(bug: boolean | null = null) {
  return await sql`
    select id,title,body_text,category,starts_at,ends_at,pinned,image_url
    from saomd.notices
    where published=true
      and starts_at <= now()
      and (ends_at is null or ends_at > now())
      and (${bug}::boolean is null or (category = 'bug') = ${bug}::boolean)
    order by pinned desc, starts_at desc, id desc
    limit 100
  `;
}

Deno.serve(async (req: Request) => {
  try {
    if (req.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "GET,OPTIONS",
          "Access-Control-Allow-Headers": "content-type"
        }
      });
    }
    if (req.method !== "GET") return json({ error: "Method not allowed" }, 405);

    const url = new URL(req.url);
    let path = url.pathname.split("/saomd-notices").pop() || "/";
    if (!path.startsWith("/")) path = "/" + path;

    if (path === "/health") {
      await sql`select 1`;
      return json({ status: "ok", service: "saomd-notices", build: 555 });
    }

    if (path === "/v1/notices") {
      const rows = await activeNotices();
      return json({
        version: 1,
        build: 555,
        scope: "scheduled-notices",
        serverTime: new Date().toISOString(),
        notices: rows
      });
    }

    if (path === "/announcement_maintenance.json") {
      return json({ maintenance: false, active: false });
    }

    if (path === "/" || path === "/announcement") {
      const bug = url.searchParams.get("tab") === "bug";
      const rows = await activeNotices(bug);
      const comeback = bug ? null : await activeComebackWeaponCrystal();
      const crystals = bug ? [] : await scheduledCrystalReruns();
      const tabs = noticeTabs("Notices", [
        ["announcement", "Announcement", !bug],
        ["announcement?tab=bug", "Bug", bug],
      ]);
      const cards = rows.map(r => noticeCard(
        `announcement-detail?id=${r.id}`, r.title, postedDate(r.starts_at), r.category,
        r.image_url ? scheduledPeriod(r.starts_at, r.ends_at) : "", r.image_url
      )).join("");
      const archive = bug ? "" : [...archivedEventNotices].map(([id, notice]) =>
        noticeCard(`event-detail?id=${id}`, notice.title, notice.date, "event")
      ).join("");
      const crystalCards = crystals.map(row => noticeCard(`event-detail?id=${row.event_id}`, row.title,
        postedDate(row.starts_at), "event", scheduledPeriod(row.starts_at, row.ends_at), row.poster)).join("");
      return html(shell("Notices", tabs + '<div class="notice-list">' +
        (comeback ? noticeCard("event-detail?id=190", "Comeback Bonus and Weapon Crystals", postedDate(comeback.starts_at),
          "event", scheduledPeriod(comeback.starts_at, comeback.ends_at), comeback.poster) : "") +
        crystalCards + (cards || (!comeback && !crystalCards ?
          `<p class="empty">There are no active ${bug ? "bug notices" : "announcements"} right now.</p>` : "")) +
        (archive ? '<h2 class="archive-heading">Archived Event Notices</h2>' + archive : "") + "</div>"));
    }

    if (path === "/event-detail") {
      const id = url.searchParams.get("id") ?? "";
      const tab = url.searchParams.get("tab") ?? "rules";
      if (!/^[1-9][0-9]{0,9}$/.test(id) || Number(id) > 2147483647 ||
          !["rules", "first", "final"].includes(tab) ||
          [...url.searchParams].length !== (url.searchParams.has("tab") ? 2 : 1)) {
        return html(detailPage("Event Details", '<p class="empty">Event not found.</p>'), 404);
      }
      if (id === "190") {
        const comeback = tab === "rules" ? await activeComebackWeaponCrystal() : null;
        if (!comeback) return html(detailPage("Comeback Bonus", '<p class="empty">This campaign is closed.</p>'), 404);
        return html(detailPage("Comeback Bonus and Weapon Crystals",
          `<p class="period">${esc(scheduledPeriod(comeback.starts_at, comeback.ends_at))}</p>` +
          `<img class="notice" src="${esc(comeback.poster)}" alt="Original Comeback Weapon Record Crystal poster">` +
          '<p>Returning accounts with 30 days of inactivity before this campaign opened qualify for the Comeback Bonus. This eligibility rule was reconstructed.</p>' +
          '<p>Log in on five different days during the campaign, then claim the 10 Weapon Record Crystals from your Gift Box.</p>' +
          `<p>Open Weapon Crystals above to choose one weapon for ${esc(comeback.cost)} crystals.</p>`));
      }
      const [master] = await sql`
        select payload->>'name' as title, payload->>'banner_image' as banner
        from saomd.master_records
        where source_name='event' and record_key=${id} and payload->>'id'=${id}
        limit 1
      `;
      const event = master ?? (id === "460301" ? { title: "The 3rd Bullet of Bullets", banner: "images/event/4603/4603_banner.png" } : null);
      if (!event?.title) return html(detailPage("Event Details", '<p class="empty">Event not found.</p>'), 404);
      const season = ({460102: 460101, 460202: 460201, 460402: 460401} as Record<string, number>)[id] ?? Number(id);
      const archivedBoB = [460101, 460201, 460301, 460401].includes(season);
      if (!archivedBoB && tab !== "rules") return html(detailPage("Event Details", '<p class="empty">Reward page not found.</p>'), 404);

      const tabs = archivedBoB ? noticeTabs("Event details", [
        ["rules", "Rules"], ["final", "Final BoB Rank Reward"], ["first", "First BoB Rank Reward"],
      ].map(([key, label]) => [`event-detail?id=${id}&tab=${key}`, label, tab === key]), "reward-tabs") : "";
      let content = "";
      if (tab === "first") {
        const rows = await sql`
          select r.rank, r.reward_type, r.amount, r.description,
            coalesce(item.payload->>'name', title.payload->>'name') as reward_name
          from saomd.bob_first_rank_rewards(${season}::integer) r
          left join saomd.master_records item on r.reward_type=1 and item.source_name='item'
            and item.payload->>'master_item_id'=r.reward_id::text
          left join saomd.master_records title on r.reward_type=101 and title.source_name='title'
            and title.record_key=r.reward_id::text
          order by r.rank, r.content_id
        `;
        const milestones = new Map<number, string[]>();
        for (const row of rows) {
          const label = row.reward_type === 4 ? "Col" : row.reward_type === 3 ? "Memory Diamonds" : row.reward_name;
          const reward = label
            ? `${Number(row.amount).toLocaleString("en-US")} × ${label}`
            : row.description;
          const list = milestones.get(row.rank) ?? [];
          list.push(`<li>${esc(reward)}</li>`);
          milestones.set(row.rank, list);
        }
        content = '<p>Rewards for reaching each BoB rank for the first time.</p>' +
          [...milestones].map(([rank, rows]) => `<details open><summary>BoB Rank ${rank}</summary><ul>${rows.join("")}</ul></details>`).join("");
      } else if (tab === "final") {
        if (season === 460401 || season === 460101) {
          const rows = await sql`
            select r.rank_min, r.rank_max, r.reward_type, r.amount, r.description,
              item.payload->>'name' as reward_name
            from (
              select * from saomd.first_bob_final_rewards() where ${season}::integer = 460101
              union all
              select * from saomd.fourth_bob_final_rewards() where ${season}::integer = 460401
            ) r
            left join saomd.master_records item on r.reward_type=1 and item.source_name='item'
              and item.payload->>'master_item_id'=r.reward_id::text
            order by r.rank_max desc, r.content_id
          `;
          const brackets = new Map<string, string[]>();
          for (const row of rows) {
            const range = `${row.rank_min}–${row.rank_max}`;
            const label = row.reward_type === 4 ? "Col" : row.reward_type === 3 ? "Memory Diamonds" : row.reward_name;
            const reward = label ? `${Number(row.amount).toLocaleString("en-US")} × ${label}` : row.description;
            const list = brackets.get(range) ?? [];
            list.push(`<li>${esc(reward)}</li>`);
            brackets.set(range, list);
          }
          if (season === 460401) {
            content = await fourthBoBSeasonStatus() +
              '<p>The reward contents come from the original 4th BoB data. Rank brackets were reconstructed from the archived first-season screen and the order of the bundles.</p>';
          } else {
            content = '<p>Season 1 is currently closed. The prizes come from the original reward data. Rank ranges below 71 were inferred from the order of the prize bundles.</p>';
          }
          content += [...brackets].map(([rank, prizes]) => `<details open><summary>BoB Rank ${rank}</summary><ul>${prizes.join("")}</ul></details>`).join("");
        } else {
          content = '<p class="empty">The original final-rank reward table for this season has yet to be recovered.</p>';
        }
      } else {
        const guidance = await moreDebanNotice(id);
        const [crystal] = id === "440401" || id === "905001" ? await scheduledCrystalReruns(Number(id)) : [];
        content = archivedBoB
          ? '<h2>Rules</h2><p>Bullet of Bullets is a timed match against one other player. Compete for the higher score before time runs out. The First BoB Rank Reward tab lists the prizes for reaching each rank.</p>'
          : guidance || archivedNotice(id) || '<h2>Event Details</h2><p class="empty">The original rules notice for this event has yet to be recovered.</p>';
        if (!archivedBoB) {
          if (crystal) {
            const earning = id === "440401"
              ? '<p>Clear <strong>Around Central Capital Arun (Hard)</strong> in <strong>Armored Beast of Calamity</strong> during the event. Finish the result screen, then claim five crystals from <strong>Gift Box</strong>. This first-clear reward was reconstructed from the archived five-crystal gift.</p>' +
                '<p>Open <strong>Weapon Crystals</strong> above during the event. Five crystals guarantee one of the six pictured ★4 weapons at equal reconstructed rates.</p>'
              : "<p>Clear <strong>The Art of Parrying: Mastery</strong> and <strong>The Art of Charging MP: Mastery</strong> in Kirito and Yuuki’s Memory Defrag Dojo. Claim both missions for five crystals each.</p>" +
                '<p>The Main Mission login rewards also award 2, 4 and 4 crystals after 2, 4 and 5 login days during this run. Claim them in order.</p>' +
                '<p>Open <strong>Weapon Crystals</strong> above during the event and spend ten crystals to choose one of the four pictured ★4 weapons. Limit one purchase per account.</p>';
            content = `<p class="period">${esc(scheduledPeriod(crystal.starts_at, crystal.ends_at))}</p>` +
              `<img class="notice" src="${esc(crystal.poster)}" alt="${esc(crystal.title)}"><h2>How to earn Weapon Record Crystals</h2>` + earning;
          } else {
            const deadline = guidance ? "" : await activeEventDeadline(id);
            const posters = await activeWeaponCrystalPosters(id);
            const period = deadline ? `<p class="period">Ends ${esc(deadline)} (SGT)</p>` : "";
            content = period + posters + content;
          }
        }
        if (season === 460401) content += await fourthBoBSeasonStatus() +
          '<p>Original event dates: July 21–August 4, 2020.</p><p>On this server, three crowns advance one BoB rank. Earned milestones are delivered through Gift Box. Col rewards appear once the game has saved a Col balance.</p>';
        const quests = await sql`
          select q.name, q.payload->>'description' as description, q.payload->>'clear_conditions' as goal
          from saomd.master_records e
          cross join lateral jsonb_to_recordset(e.payload->'quests') as x(quest_id bigint, event_id integer)
          join saomd.quests q on q.id=x.quest_id
          where e.source_name='event_quest_2' and e.record_key=${String(season)} and x.event_id=${season}
          order by q.id limit 40
        `;
        if (quests.length) {
          content += "<h2>Quest Details</h2>" + quests.map(q =>
            `<details><summary>${esc(q.name)}</summary><p class="notice-copy">${esc(String(q.description ?? "").replaceAll("\\n", "\n"))}</p>` +
            (q.goal ? `<p><strong>Goal</strong> ${esc(q.goal)}</p>` : "") + "</details>"
          ).join("");
        }
      }
      return html(detailPage(event.title, `<!--saomd-event-banner-->${tabs}${content}`), 200, event.banner);
    }

    if (path === "/announcement-detail") {
      const id = Number(url.searchParams.get("id"));
      if (!Number.isSafeInteger(id) || id < 1) return html(detailPage("Out of Date Notice", '<p class="empty">Notice not found.</p>'), 404);
      const rows = await sql`
        select id,title,body_text,category,starts_at,ends_at,pinned,image_url
        from saomd.notices
        where id=${id}
          and published=true
          and starts_at <= now()
          and (ends_at is null or ends_at > now())
        limit 1
      `;
      if (!rows.length) return html(detailPage("Out of Date Notice", '<p class="empty">Notice not found or no longer active.</p>'), 404);
      const r = rows[0];
      const img = r.image_url ? `<img class="notice" src="${esc(r.image_url)}" alt="">` : "";
      return html(detailPage(r.title,
        `${img}<p class="period">${esc(scheduledPeriod(r.starts_at, r.ends_at))}</p>
         ${noticeBody(r.body_text)}`, r.category === "bug" ? "announcement?tab=bug" : "announcement"));
    }

    return json({ error: "Not found" }, 404);
  } catch (e) {
    console.error("saomd-notices", e);
    return json({ error: "Notices service unavailable" }, 500);
  }
});
