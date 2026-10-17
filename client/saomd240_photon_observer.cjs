/* Observation only; no automatic installation. ARMv7 2.4.0 ONLY.
 * Host must first run saomd240_archive.py against the exact supplied APK.
 * Prefix checks are an additional guard, not a full runtime image hash.
 * No NativeFunction, memory writes, forced connect/service, or result overrides.
 */
'use strict';
function installSAOMD240PhotonTrace(profile, env = globalThis) {
  if (env.Process.arch !== 'arm' || env.Process.pointerSize !== 4)
    throw Error('requires verified ARMv7 2.4.0; build555 ARM64 is incompatible');
  const library = env.Process.getModuleByName('libcocos2dcpp.so');
  const addresses = new Set();
  const prepared = profile.map(row => {
    if (typeof row.name !== 'string' || !row.name.startsWith('_ZN9ExitGames13LoadBalancing6Client') ||
        !Number.isSafeInteger(row.rva) || row.rva < 1 || !(row.rva & 1) ||
        typeof row.prefix !== 'string' || !/^(?:[0-9a-f]{2}){6,12}$/.test(row.prefix))
      throw Error('invalid original symbol profile');
    if (addresses.has(row.rva)) throw Error('duplicate hook address');
    addresses.add(row.rva);
    const offset = row.rva - 1;
    if (offset + row.prefix.length / 2 > library.size) throw Error('symbol outside module');
    const bytes = new Uint8Array(library.base.add(offset).readByteArray(row.prefix.length / 2));
    const actual = Array.from(bytes, b => b.toString(16).padStart(2, '0')).join('');
    if (actual !== row.prefix) throw Error('wrong native instruction prefix: ' + row.name);
    return {row, address: library.base.add(row.rva)};
  });
  if (prepared.length !== 7) throw Error('complete seven-method profile required');
  const handles = [], counters = new Map();
  let sequence = 0;
  try {
    for (const {row, address} of prepared) {
      handles.push(env.Interceptor.attach(address, {
        onEnter(args) {
          this.client = args[0].toString();
          this.event = ++sequence;
          const key = this.client + ':' + row.name;
          const count = (counters.get(key) || 0) + 1;
          counters.set(key, count);
          this.logReturn = !row.name.includes('serviceEb') && !row.name.includes('getLocalPlayerEv');
          if (!row.name.includes('serviceEb') || count === 1 || count % 600 === 0)
            env.send({scope:'saomd240-photon-observation', phase:'enter', sequence:this.event,
              client:this.client, symbol:row.name, count});
        },
        onLeave(result) {
          if (this.logReturn) {
            const event = {scope:'saomd240-photon-observation', phase:'leave',
              sequence:this.event, client:this.client, symbol:row.name};
            if (/Client(?:7connect|12opCreateRoom|10opJoinRoom)/.test(row.name))
              event.accepted = result.toInt32() !== 0;
            env.send(event);
          }
          // No argument/return writes, no account/auth/property data captured.
        }
      }));
    }
  } catch (error) {
    for (const handle of handles) handle.detach();
    throw error;
  }
  return {stop() { for (const handle of handles) handle.detach(); }, counters};
}
if (typeof module !== 'undefined') module.exports = {installSAOMD240PhotonTrace};
else globalThis.installSAOMD240PhotonTrace = installSAOMD240PhotonTrace;
