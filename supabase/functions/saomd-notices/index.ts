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
      return html(shell("Notices", tabs + '<div class="notice-list">' +
        (cards || `<p class="empty">There are no active ${bug ? "bug notices" : "announcements"} right now.</p>`) +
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
        if (season === 460401) {
          const rows = await sql`
            select r.rank_min, r.rank_max, r.reward_type, r.amount, r.description,
              item.payload->>'name' as reward_name
            from saomd.fourth_bob_final_rewards() r
            left join saomd.master_records item on r.reward_type=1 and item.source_name='item'
              and item.payload->>'master_item_id'=r.reward_id::text
            order by r.rank_max desc, r.content_id
          `;
          const [status] = await sql`select closed_at from saomd.fourth_bob_finalization where event_id=460401`;
          const brackets = new Map<string, string[]>();
          for (const row of rows) {
            const range = `${row.rank_min}–${row.rank_max}`;
            const label = row.reward_type === 4 ? "Col" : row.reward_type === 3 ? "Memory Diamonds" : row.reward_name;
            const reward = label ? `${Number(row.amount).toLocaleString("en-US")} × ${label}` : row.description;
            const list = brackets.get(range) ?? [];
            list.push(`<li>${esc(reward)}</li>`);
            brackets.set(range, list);
          }
          content = '<p>Final prizes go to Gift Box once the season closes. The reward contents come from the original 4th BoB data. Rank brackets were reconstructed from the archived first-season screen and the order of the bundles.</p>' +
            (status ? `<p>Season closed ${esc(fmt(status.closed_at))} SGT.</p>` : '<p>The current season is open.</p>') +
            [...brackets].map(([rank, prizes]) => `<details open><summary>BoB Rank ${rank}</summary><ul>${prizes.join("")}</ul></details>`).join("");
        } else if (season === 460101) {
          // These four brackets are visible in the first-season reference.
          const brackets = [["96–100",50,500000],["91–95",45,450000],["81–90",40,400000],["71–80",35,350000]];
          content = '<p>Recovered first-season brackets. The remaining prizes and material names are still being verified.</p>' +
            brackets.map(([rank, diamonds, col]) => `<div class="card"><strong>BoB Rank ${rank}</strong><ul><li>Memory Diamonds ×${diamonds}</li><li>${Number(col).toLocaleString("en-US")} Col</li></ul></div>`).join("");
        } else {
          content = '<p class="empty">The original final-rank reward table for this season has yet to be recovered.</p>';
        }
      } else {
        content = archivedBoB
          ? '<h2>Rules</h2><p>Bullet of Bullets is a timed match against one other player. Compete for the higher score before time runs out. The First BoB Rank Reward tab lists the prizes for reaching each rank.</p>'
          : archivedNotice(id) || '<h2>Event Details</h2><p class="empty">The original rules notice for this event has yet to be recovered.</p>';
        if (season === 460401) content += '<p>Original event dates: July 21–August 4, 2020.</p><p>On this server, three crowns advance one BoB rank. Earned milestones are delivered through Gift Box. Col rewards appear once the game has saved a Col balance.</p>';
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
