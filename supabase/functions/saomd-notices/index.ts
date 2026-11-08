import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import postgres from "npm:postgres@3.4.9";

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

const archivedEventNotices = new Map<string, {title: string; body: string[]; source: string}>([
  ["702401", {
    title: "The guys are performing in Memory Defrag!",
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
  return `<h2>Archived Event Notice</h2><div class="body"><strong>${esc(notice.title)}</strong>` +
    notice.body.map(paragraph => `<p>${esc(paragraph)}</p>`).join("") +
    `<p class="meta" data-archive-source="${esc(notice.source)}">Source: Original in-game notice preserved by the Wayback Machine.</p></div>`;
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

const shell = (title: string, content: string, header = "Notices") => `<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<title>${esc(title)}</title>
<style>
html,body{margin:0;padding:0;background:#f4f4f4;color:#34383d;font-family:Arial,"Noto Sans",sans-serif}
.header{background:#28b9ad;color:white;padding:14px 16px;font-size:20px;font-weight:700}
.wrap{padding:10px}
.card{display:block;background:#fff;border:1px solid #d8dcdf;border-radius:3px;margin:0 0 10px;padding:13px 14px;text-decoration:none;color:#34383d;box-shadow:0 1px 2px rgba(0,0,0,.08)}
.title{font-size:17px;font-weight:700;margin-bottom:7px}
.meta{font-size:12px;color:#7b858d}
.tag{display:inline-block;background:#e7f7f5;color:#178b82;border-radius:2px;padding:2px 6px;margin-right:6px;text-transform:uppercase;font-size:10px;font-weight:700}
.body{background:#fff;border:1px solid #d8dcdf;border-radius:3px;padding:16px;line-height:1.55;white-space:pre-wrap}
.back{display:inline-block;margin:0 0 10px;color:#178b82;text-decoration:none;font-weight:700}
nav{display:flex;gap:4px;margin:0 0 12px;flex-wrap:wrap}nav a{flex:1;text-align:center;padding:12px 8px;background:#fff;border:1px solid #ccc;color:#34383d;text-decoration:none;font-weight:bold}nav a[aria-current]{background:#f9a817;color:#191919}details{margin:8px 0;background:#fff;border:1px solid #ccc;padding:12px}summary{font-weight:bold}ul{padding-left:22px}li{margin:5px 0}
.empty{background:#fff;border:1px solid #d8dcdf;border-radius:3px;padding:20px;text-align:center;color:#77818a}
img.notice{display:block;max-width:100%;height:auto;margin:0 0 12px}
</style>
</head>
<body><div class="header">${esc(header)}</div><div class="wrap">${content}</div></body>
</html>`;

async function activeNotices() {
  return await sql`
    select id,title,body_text,category,starts_at,ends_at,pinned,image_url
    from saomd.notices
    where published=true
      and starts_at <= now()
      and (ends_at is null or ends_at > now())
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
      const rows = await activeNotices();
      const cards = rows.length ? rows.map((r: any) => {
        const period = r.ends_at
          ? `${fmt(r.starts_at)} – ${fmt(r.ends_at)}`
          : `From ${fmt(r.starts_at)}`;
        const img = r.image_url
          ? `<img class="notice" src="${esc(r.image_url)}" alt="">`
          : "";
        return `<a class="card" href="announcement-detail?id=${encodeURIComponent(String(r.id))}">
          ${img}<div class="title">${esc(r.title)}</div>
          <div class="meta"><span class="tag">${esc(r.category)}</span>${esc(period)}</div>
        </a>`;
      }).join("") : '<div class="empty">There are no active notices right now.</div>';
      const archive = [...archivedEventNotices].map(([id, notice]) =>
        `<a class="card" href="event-detail?id=${id}"><div class="title">${esc(notice.title)}</div><span class="tag">Archive</span></a>`
      ).join("");
      return html(shell("Notices", cards + (archive ? "<h2>Archived Event Notices</h2>" + archive : "")));
    }

    if (path === "/event-detail") {
      const id = url.searchParams.get("id") ?? "";
      const tab = url.searchParams.get("tab") ?? "rules";
      if (!/^[1-9][0-9]{0,9}$/.test(id) || Number(id) > 2147483647 ||
          !["rules", "first", "final"].includes(tab) ||
          [...url.searchParams].length !== (url.searchParams.has("tab") ? 2 : 1)) {
        return html(shell("Event", '<div class="empty">Event not found.</div>', "Event Details"), 404);
      }
      const [master] = await sql`
        select payload->>'name' as title, payload->>'banner_image' as banner
        from saomd.master_records
        where source_name='event' and record_key=${id} and payload->>'id'=${id}
        limit 1
      `;
      const event = master ?? (id === "460301" ? { title: "The 3rd Bullet of Bullets", banner: "images/event/4603/4603_banner.png" } : null);
      if (!event?.title) return html(shell("Event", '<div class="empty">Event not found.</div>', "Event Details"), 404);
      const season = ({460102: 460101, 460202: 460201, 460402: 460401} as Record<string, number>)[id] ?? Number(id);
      const archivedBoB = [460101, 460201, 460301, 460401].includes(season);
      if (!archivedBoB && tab !== "rules") return html(shell("Event", '<div class="empty">Reward page not found.</div>', "Event Details"), 404);

      const tabs = archivedBoB ? '<nav aria-label="Event details">' + [
        ["rules", "Rules"], ["first", "First BoB Rank Reward"], ["final", "Final BoB Rank Reward"],
      ].map(([key, label]) => `<a href="event-detail?id=${id}&amp;tab=${key}"${tab === key ? ' aria-current="page"' : ''}>${label}</a>`).join("") + "</nav>" : "";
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
          ? '<h2>Rules</h2><div class="body">Bullet of Bullets is a timed match against one other player. Compete for the higher score before time runs out. The First BoB Rank Reward tab lists the prizes for reaching each rank.</div>'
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
            `<details><summary>${esc(q.name)}</summary><p class="body">${esc(String(q.description ?? "").replaceAll("\\n", "\n"))}</p>` +
            (q.goal ? `<p><strong>Goal</strong> ${esc(q.goal)}</p>` : "") + "</details>"
          ).join("");
        }
      }
      return html(shell(event.title, `<div class="card"><!--saomd-event-banner--><div class="title">${esc(event.title)}</div></div>${tabs}${content}`,
        archivedBoB ? "Bullet of Bullets" : "Event Details"), 200, event.banner);
    }

    if (path === "/announcement-detail") {
      const id = Number(url.searchParams.get("id"));
      if (!Number.isSafeInteger(id) || id < 1) return html(shell("Notice", '<div class="empty">Notice not found.</div>'), 404);
      const rows = await sql`
        select id,title,body_text,category,starts_at,ends_at,pinned,image_url
        from saomd.notices
        where id=${id}
          and published=true
          and starts_at <= now()
          and (ends_at is null or ends_at > now())
        limit 1
      `;
      if (!rows.length) return html(shell("Notice", '<a class="back" href="announcement">← Back</a><div class="empty">Notice not found or no longer active.</div>'), 404);
      const r: any = rows[0];
      const img = r.image_url ? `<img class="notice" src="${esc(r.image_url)}" alt="">` : "";
      const period = r.ends_at ? `${fmt(r.starts_at)} – ${fmt(r.ends_at)}` : `From ${fmt(r.starts_at)}`;
      return html(shell(String(r.title),
        `<a class="back" href="announcement">← Back</a>
         <div class="card"><div class="title">${esc(r.title)}</div>
         <div class="meta"><span class="tag">${esc(r.category)}</span>${esc(period)}</div></div>
         <div class="body">${img}${esc(r.body_text)}</div>`));
    }

    return json({ error: "Not found" }, 404);
  } catch (e) {
    console.error("saomd-notices", e);
    return json({ error: "Notices service unavailable" }, 500);
  }
});
