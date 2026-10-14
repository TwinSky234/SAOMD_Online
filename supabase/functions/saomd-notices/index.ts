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

function html(body: string, status = 200) {
  const h = new Headers();
  h.set("content-type", "text/html; charset=utf-8");
  h.set("cache-control", "no-store");
  h.set("content-disposition", "inline");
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
.empty{background:#fff;border:1px solid #d8dcdf;border-radius:3px;padding:20px;text-align:center;color:#77818a}
img.notice{display:block;max-width:100%;height:auto;margin:0 0 12px}
</style>
</head>
<body><div class="header">Notices</div><div class="wrap">${content}</div></body>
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
      return html(shell("Notices", cards));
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
