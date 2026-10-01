/* Build-555 result records only. No GameApi callback, wallet or inventory writes. */
'use strict';
globalThis.SAOMDNativeScoutResult = (() => {
  const STRIDE = 0x58;
  const fields = [
    ['master_data_id', 0, true], ['user_data_id', 4, false],
    ['character_replace_item_id', 8, false], ['item_type', 12, true],
    ['amount', 16, false], ['total', 20, false],
    ['animation_rarity', 24, false], ['replace_item_amount', 28, false]
  ];
  function validate(items) {
    if (!Array.isArray(items) || ![1, 11].includes(items.length))
      throw Error('expected one or eleven result records');
    for (const item of items) {
      if (!item || typeof item !== 'object') throw Error('result object required');
      for (const [name, , unsigned] of fields) {
        const value = item[name];
        if (!Number.isInteger(value) || value < 0 || value > (unsigned ? 0xffffffff : 0x7fffffff))
          throw Error('invalid ' + name);
      }
      if (!item.master_data_id || !item.user_data_id) throw Error('positive identities required');
      if (item.id !== item.user_data_id || item.master_character_id !== item.master_data_id)
        throw Error('character identity aliases must match');
      if (!Number.isInteger(item.level) || item.level < 1 || item.level > 0x7fffffff)
        throw Error('invalid level');
      if (typeof item.is_new !== 'boolean' || typeof item.is_evolution !== 'boolean')
        throw Error('explicit result flags required');
    }
    return items;
  }
  function create(base, codec) {
    const allocate = new NativeFunction(base.add(0x97aeb0), 'pointer', ['ulong']);
    const copyMap = new NativeFunction(base.add(0xb0c230), 'void', ['pointer', 'pointer']);
    const destroyVector = new NativeFunction(base.add(0xc04328), 'void', ['pointer']);
    function build(items, animationLocalId = null) {
      validate(items);
      if (animationLocalId !== null &&
          (!Number.isInteger(animationLocalId) || animationLocalId < 1 ||
           animationLocalId > 0x7fffffff))
        throw Error('invalid animation local id alias');
      const vector = Memory.alloc(24);
      vector.writeByteArray(new Array(24).fill(0));
      let disposed = false;
      const owner = {
        vector,
        dispose() {
          if (disposed) return;
          // The registered Scout event drives an asynchronous animation/result
          // scene and retains pointers into this vector after the native event
          // callback returns. Keep those records alive for the process lifetime;
          // Android reclaims them on process exit. This is intentionally bounded
          // by registered Scout use and avoids freeing the result vector while
          // the original result scene is still consuming it.
          if (globalThis.SAOMDR5RegisteredScoutMode === true) return;
          disposed = true;
          destroyVector(vector);
        },
        snapshot() {
          if (disposed) throw Error('result records already disposed');
          const start = vector.readPointer(), end = vector.add(8).readPointer();
          const bytes = end.sub(start).toInt32();
          if (bytes !== items.length * STRIDE) throw Error('result vector extent mismatch');
          return items.map((_, index) => {
            const record = start.add(index * STRIDE), result = {};
            for (const [name, offset, unsigned] of fields)
              result[name] = unsigned ? record.add(offset).readU32() : record.add(offset).readS32();
            result.is_new = !!record.add(0x20).readU8();
            result.is_evolution = !!record.add(0x21).readU8();
            const map = record.add(0x28);
            result.id = codec.int(map, 'id');
            result.master_character_id = codec.uint(map, 'master_character_id');
            result.level = codec.int(map, 'level');
            result.retained_rarity = codec.int(map, 'animation_rarity');
            return result;
          });
        }
      };
      try {
        const start = allocate(items.length * STRIDE);
        if (start.isNull()) throw Error('result allocation failed');
        start.writeByteArray(new Array(items.length * STRIDE).fill(0));
        vector.writePointer(start);
        vector.add(8).writePointer(start);
        vector.add(16).writePointer(start.add(items.length * STRIDE));
        items.forEach((item, index) => {
          const record = start.add(index * STRIDE);
          for (const [name, offset, unsigned] of fields) {
            const value=name==='user_data_id'&&animationLocalId!==null&&item.is_new?
              animationLocalId:item[name];
            if (unsigned) record.add(offset).writeU32(value);
            else record.add(offset).writeS32(value);
          }
          record.add(0x20).writeU8(item.is_new ? 1 : 0);
          record.add(0x21).writeU8(item.is_evolution ? 1 : 0);
          vector.add(8).writePointer(record.add(STRIDE));
          codec.withMap(item, map => copyMap(record.add(0x28), map));
        });
        return owner;
      } catch (error) { owner.dispose(); throw error; }
    }
    function parse(items) { return build(items, null); }
    function parsePresentation(items, animationLocalId = 1) {
      return build(items, animationLocalId);
    }
    return Object.freeze({parse, parsePresentation});
  }
  function selfTest(base, codec) {
    const adapter = create(base, codec);
    for (const count of [1, 11]) {
      // Synthetic IDs are never delivered to GameApi or the master-data lookup.
      const items = Array.from({length: count}, (_, index) => ({
        master_data_id: 4000000000 + index, user_data_id: 555001 + index,
        id: 555001 + index, master_character_id: 4000000000 + index, level: index + 1,
        character_replace_item_id: 0, item_type: 1, amount: 1, total: index + 1,
        animation_rarity: 4 + index % 3, replace_item_amount: 0,
        is_new: index % 2 === 0, is_evolution: false
      }));
      const owner = adapter.parse(items);
      try {
        // The codec's source maps have already been destroyed; these must be copies.
        const actual = owner.snapshot();
        actual.forEach((record, index) => {
          for (const key of Object.keys(items[index]))
            if (record[key] !== items[index][key]) throw Error('result record mismatch: ' + key);
          if (record.retained_rarity !== items[index].animation_rarity)
            throw Error('retained result map mismatch');
        });
      } finally { owner.dispose(); }
    }
    return {event: 'native-scout-result-test', accepted: true, build: 555,
      counts: [1, 11], gameplayChanged: false};
  }
  return Object.freeze({validate, create, selfTest});
})();
