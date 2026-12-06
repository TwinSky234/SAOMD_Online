import asset from './default-scout.json' with {type:'json'};
export const defaultScoutPath='banner-preview/dream_stage_default.jpg';
const bytes=Uint8Array.from(atob(asset.base64),c=>c.charCodeAt(0));
const sha=[...new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))].map(n=>n.toString(16).padStart(2,'0')).join('');
if(bytes.length!==232227||asset.bytes!==bytes.length||sha!==asset.sha256||sha!=='190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71'||bytes[0]!==255||bytes[1]!==216||bytes[2]!==255)
 throw new Error('Pinned Scout default artwork changed');
// Exact public static file only; Android's PNG manifest and route stay intact.
export function defaultScoutResponse(method){
 if(method!=='GET'&&method!=='HEAD')throw new Error('Read-only artwork');
 return new Response(method==='HEAD'?null:new Uint8Array(bytes),{headers:{'Content-Type':'image/jpeg','Content-Length':String(bytes.length),
  'X-Content-SHA256':sha,'X-Content-Type-Options':'nosniff','Cache-Control':'no-store'}});
}
