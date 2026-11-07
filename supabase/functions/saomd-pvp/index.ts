import postgres from 'postgres';

const sql = postgres(Deno.env.get('SUPABASE_DB_URL')!, {
  prepare: false, max: 1, idle_timeout: 10, connect_timeout: 10, max_lifetime: 60,
});
const eventId = 460401;
const json = (value: unknown, status = 200) => new Response(JSON.stringify(value), {
  status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
});

async function readAction(req: Request, battle: boolean) {
  const reader = req.body?.getReader();
  if (!reader) throw Error('Body required');
  const bytes = new Uint8Array(512);
  let length = 0;
  while (true) {
    const part = await reader.read();
    if (part.done) break;
    if (length + part.value.length > bytes.length) {
      await reader.cancel();
      throw Error('Body too large');
    }
    bytes.set(part.value, length);
    length += part.value.length;
  }
  const body = JSON.parse(new TextDecoder().decode(bytes.subarray(0, length)));
  if (body?.protocol !== 1 || body.event_id !== eventId ||
      !['match', 'poll', 'cancel', 'finish', ...(battle ? ['room_ready', 'room_joined'] : [])].includes(body.action) ||
      typeof body.session_id !== 'string' ||
      !/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/.test(body.session_id)) {
    throw Error('Invalid matchmaking request');
  }
  return body;
}

Deno.serve(async (req) => {
  const url = new URL(req.url);
  const battle = url.pathname.endsWith('/saomd-pvp/battle');
  if ((!battle && !url.pathname.endsWith('/saomd-pvp/matchmaking')) || url.search) return json({ error: 'Not found' }, 404);
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405);
  const auth = req.headers.get('Authorization') ?? '';
  if (!/^Bearer [A-Za-z0-9_-]{43}$/.test(auth)) return json({ error: 'Authentication required' }, 401);
  let action;
  try {
    action = await readAction(req, battle);
  } catch {
    return json({ error: 'Invalid matchmaking request' }, 422);
  }
  try {
    const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(auth.slice(7)));
    const hash = Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, '0')).join('');
    const [owner] = await sql`select p.id, i.native_user_id::integer as native_user_id
      from saomd.players p join saomd.multiplayer_identities i on i.player_id = p.id
      where p.token_sha256 = ${hash} and p.player_code is not null`;
    if (!owner || owner.native_user_id < 100000000) return json({ error: 'Mapped account required' }, 401);
    const scope = { protocol: 1, event_id: eventId, user_id: owner.native_user_id };
    const args = [owner.id, action.session_id, action.action];
    const query = battle
      ? 'select saomd.fourth_bob_battle_ticket($1::uuid, $2::uuid, $3::text) as ticket'
      : 'select saomd.fourth_bob_ticket($1::uuid, $2::uuid, $3::text) as ticket';
    const [row] = await sql.unsafe(query, args);
    if (!row.ticket) return json({ error: 'Matchmaking session unavailable' }, 409);
    return json({ ...scope, ...row.ticket });
  } catch {
    return json({ error: 'Matchmaking unavailable' }, 503);
  }
});
