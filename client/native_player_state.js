/* Read-only build-555 inventory snapshot, called on the game's Scout thread. */
'use strict';
globalThis.SAOMDNativePlayerState = (() => {
  function create(base) {
    const readMaster = new NativeFunction(base.add(0xb2c9d0), 'uint', ['pointer']);
    const readLevel = new NativeFunction(base.add(0xb2d224), 'int', ['pointer']);
    function capture(api) {
      if (api.isNull()) throw Error('missing GameApi');
      const driver = api.add(0x10).readPointer();
      if (driver.isNull() || !driver.readPointer().equals(base.add(0x2203158)))
        throw Error('expected offline DummyDriver');
      const begin = api.add(0xe0).readPointer(), end = api.add(0xe8).readPointer();
      if (begin.isNull() || end.compare(begin) <= 0 || end.compare(begin.add(4096 * 8)) > 0)
        throw Error('empty or invalid character vector');
      const bytes = end.sub(begin).toInt32();
      if (bytes % 8) throw Error('misaligned character vector');
      const ids = new Set(), masters = new Set(), characters = [];
      for (let offset = 0; offset < bytes; offset += 8) {
        const character = begin.add(offset).readPointer();
        if (character.isNull()) throw Error('null character in vector');
        const id = character.add(0x10).readS32();
        const master_character_id = readMaster(character.add(0x18));
        const level = readLevel(character.add(0x70));
        if (!Number.isInteger(id) || id <= 0 || ids.has(id)) throw Error('invalid or duplicate owned ID');
        if (!Number.isInteger(master_character_id) || master_character_id <= 0 || masters.has(master_character_id))
          throw Error('invalid or duplicate character master');
        if (!Number.isInteger(level) || level < 1 || level > 1000) throw Error('invalid character level');
        ids.add(id); masters.add(master_character_id);
        characters.push({id, master_character_id, level});
      }
      if (!api.add(0xe0).readPointer().equals(begin) || !api.add(0xe8).readPointer().equals(end))
        throw Error('character vector changed during capture');
      const gameApiDiamonds = api.add(0x620).readS32();
      if (gameApiDiamonds < 0) throw Error('invalid client diamond balance');
      return {event: 'scout-preview-player-state', version: 1, build: 555,
        scope: 'client-character-identities-and-levels', complete: true,
        count: characters.length, gameApiDiamonds, characters, gameplayChanged: false};
    }
    return Object.freeze({capture});
  }
  return Object.freeze({create});
})();
