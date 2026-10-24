export const BUCKET = 'saomd-original-startup';
export function indexCatalog(catalog) {
  if (catalog.schema !== 1 || catalog.complete_native_release !== false ||
      catalog.scope !== 'exact-original-startup-ui-subset') throw Error('invalid catalog scope');
  const aliases = new Map(), objects = new Map();
  for (const file of catalog.files) {
    if (!/^[a-f0-9]{64}$/.test(file.sha256) || !/^[a-f0-9]{32}$/.test(file.md5) ||
        !Number.isSafeInteger(file.byte_size) || file.byte_size <= 0 || file.byte_size > 8388608 ||
        file.storage_key !== 'build510-startup-v1/' + file.sha256) throw Error('invalid object');
    const previous = objects.get(file.sha256);
    if (previous && previous.byte_size !== file.byte_size) throw Error('conflicting object');
    objects.set(file.sha256, file);
    for (const alias of file.aliases) {
      if (!alias.startsWith('/assets/en/') || /[%?#\\]/.test(alias) ||
          alias.split('/').some(x => x === '.' || x === '..')) throw Error('invalid alias');
      if (aliases.has(alias) && aliases.get(alias).sha256 !== file.sha256) throw Error('conflicting alias');
      aliases.set(alias, file);
    }
  }
  if (catalog.total_bytes !== catalog.files.reduce((sum,x)=>sum+x.byte_size,0)) throw Error('invalid total');
  return { aliases, objects };
}
export async function sha256(bytes) {
  return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', bytes)),
    x=>x.toString(16).padStart(2,'0')).join('');
}
export async function authorized(header, config, now = Date.now()) {
  if (!config.enabled || now >= config.expires_at || !header?.startsWith('Bearer ')) return false;
  const token=header.slice(7);
  return /^[a-f0-9]{64}$/.test(token) && await sha256(new TextEncoder().encode(token)) === config.sha256;
}
