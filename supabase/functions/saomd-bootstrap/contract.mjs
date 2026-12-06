/* Pure contract helpers shared by the Edge Function and offline unit tests. */
export const PROJECT = 'dwttylsjxqgpukszxayf';
export const CONTENT_BUCKET = 'saomd-content';
const base64Url = /^[A-Za-z0-9_-]{43}$/;
const safeSegments = /^[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*(?:\/[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*)*$/;

export function parseRegistration(value) {
  if (value === null || typeof value !== 'object' || Array.isArray(value) ||
      Object.keys(value).some(x => !['credential','protocol','client_build'].includes(x)) ||
      value.protocol !== 1 || value.client_build !== 555 ||
      typeof value.credential !== 'string' || !base64Url.test(value.credential)) {
    throw new Error('Invalid registration contract');
  }
  const encoded = value.credential.replaceAll('-', '+').replaceAll('_', '/');
  let raw;
  try { raw = atob(encoded + '='); } catch { throw new Error('Invalid credential encoding'); }
  if (raw.length !== 32) throw new Error('Expected a 256-bit credential');
  const canonical = btoa(raw).replaceAll('+','-').replaceAll('/','_').replaceAll('=','');
  if (canonical !== value.credential) throw new Error('Noncanonical credential');
  return { credential: value.credential };
}

export function publicPlayer(row, created) {
  // Never return the bearer credential or stored token hash.
  return { protocol: 1, player_id: row.id, player_code: row.player_code,
    created: !!created, client_build: 555 };
}

export function parseManifestRequest(url) {
  const build = url.searchParams.get('build');
  const channel = url.searchParams.get('channel') || 'stable';
  if (!/^[0-9]{1,9}$/.test(build ?? '') || Number(build) <= 0 ||
      !['stable','pilot'].includes(channel)) throw new Error('Invalid manifest request');
  return { build: Number(build), channel };
}

export function safePath(s) {
  if (typeof s !== 'string' || s.length < 1 || s.length > 220 || !safeSegments.test(s) ||
      s.split('/').some(p => p === '.' || p === '..') || s.startsWith('/')) {
    throw new Error('Unsafe content path');
  }
  return s;
}

export function manifestFor(release, objects) {
  if (!release) return { schema: 1, revision: 0, required: false,
    min_client_build: 555, max_client_build: null, total_download_bytes: 0, files: [] };
  const files = objects.map(r => {
    const logical_path = safePath(r.logical_path);
    const storage_key = safePath(r.storage_key);
    const byte_size = Number(r.byte_size);
    if (!Number.isSafeInteger(byte_size) || byte_size < 1 || byte_size > 2147483647 ||
        !/^[0-9a-f]{64}$/.test(r.sha256)) throw new Error('Invalid published content metadata');
    const url = 'https://' + PROJECT + '.supabase.co/storage/v1/object/public/' + CONTENT_BUCKET + '/' +
      storage_key.split('/').map(encodeURIComponent).join('/');
    return { logical_path, byte_size, sha256: r.sha256, media_type: r.media_type, url };
  });
  const total = files.reduce((acc, f) => acc + f.byte_size, 0);
  if (!Number.isSafeInteger(total)) throw new Error('Content revision exceeds safe transfer total');
  return { schema: 1, revision: Number(release.revision), required: release.required,
    min_client_build: release.min_client_build,
    max_client_build: release.max_client_build ?? null,
    total_download_bytes: total, files };
}
