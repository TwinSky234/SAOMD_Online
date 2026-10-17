const UUID=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
export function parseIdentityRequest(value) {
  if(!value || typeof value!=='object' || Array.isArray(value) ||
     Object.keys(value).length!==2 || value.protocol!==1 || value.client_build!==555 ||
     Object.keys(value).some(k=>k!=='protocol' && k!=='client_build'))
    throw Error('Invalid identity request');
  return {protocol:1,client_build:555};
}
export function multiplayerIdentity(row, authenticatedPlayerId) {
  if(!row || !UUID.test(authenticatedPlayerId) || row.player_id!==authenticatedPlayerId ||
     !/^SAO-[A-F0-9]{20}$/.test(row.player_code) ||
     !Number.isSafeInteger(row.native_user_id) || row.native_user_id<100000000 ||
     row.native_user_id>2147483647)throw Error('Incomplete multiplayer identity');
  return {version:1,build:555,scope:'registered-multiplayer-identity',complete:true,
    player_id:row.player_id,player_code:row.player_code,
    native_user_id:String(row.native_user_id)};
}
export async function readIdentity(sql, playerId, allocate=false) {
  // UUID always comes from the verified installation bearer, never input.
  if(allocate)await sql`
    insert into saomd.multiplayer_identities(player_id)
    select id from saomd.players where id=${playerId} and player_code is not null
    on conflict(player_id) do nothing`;
  const rows=await sql`
    select p.id as player_id,p.player_code,m.native_user_id
    from saomd.players p join saomd.multiplayer_identities m on m.player_id=p.id
    where p.id=${playerId} and p.player_code is not null`;
  if(rows.length!==1)throw Error('Multiplayer identity unavailable');
  return multiplayerIdentity(rows[0],playerId);
}
