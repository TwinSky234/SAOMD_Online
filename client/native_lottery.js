/* Build-555 banner objects. Requires a verified native codec and executable hash.
 * No hooks, UI changes, server requests or draw submission are installed here.
 */
'use strict';
globalThis.SAOMDNativeLottery = (() => {
  const SIZE = 0xe8;
  function validate(entry) {
    if (!entry || !entry.info || !Array.isArray(entry.price_list)) throw Error('banner structure required');
    const info = entry.info;
    if (!Number.isInteger(info.id) || info.id <= 0 || info.id > 0xffffffff) throw Error('invalid banner id');
    // Type 1 is filtered by the offline equipment-release gate. Do not silently leak it.
    if (info.type !== 2 && !(globalThis.SAOMDTutorialScoutEnabled === true && info.type === 4 && info.id === 4005 && entry.price_list.length === 1 && entry.price_list[0].price === 0)) throw Error('only explicit normal character-banner type 2 is supported');
    if (typeof info.name !== 'string' || typeof info.description !== 'string') throw Error('banner text required');
    if (entry.price_list.length < 1 || entry.price_list.length > 2) throw Error('one or two explicit prices required');
    const counts = new Set();
    for (const price of entry.price_list) {
      if (!price || ![1, 2].includes(price.count_type) || counts.has(price.count_type)) throw Error('invalid or duplicate count type');
      counts.add(price.count_type);
      for (const key of ['consume_type', 'price']) {
        if (!Number.isInteger(price[key]) || price[key] < 0 || price[key] > 0x7fffffff) throw Error('invalid ' + key);
      }
      for (const key of ['consume_master_item_id', 'remain_limit_count', 'bonus_item_id']) {
        if (!Number.isInteger(price[key]) || price[key] < 0 || price[key] > 0xffffffff) throw Error('invalid ' + key);
      }
    }
    // Disassembly c5ee24 loads the info map, not the price map, for this field.
    if (typeof info.button_image_path !== 'string') throw Error('info.button_image_path required');
    return entry;
  }
  function create(base, codec) {
    const allocate = new NativeFunction(base.add(0x97aeb0), 'pointer', ['ulong']);
    const release = new NativeFunction(base.add(0x97bf60), 'void', ['pointer']);
    const hydrate = new NativeFunction(base.add(0xc5e14c), 'void', ['pointer', 'pointer']);
    const destroy = new NativeFunction(base.add(0xc3ec34), 'void', ['pointer']);
    const deliver = new NativeFunction(base.add(0xe25838), 'void', ['pointer', 'pointer', 'pointer', 'pointer']);
    const liveBanners = new Map();
    let stepOffset = null;
    function parse(entry) {
      validate(entry);
      // Validate/parse JSON before allocating the owning native banner.
      return codec.withMap(entry, map => {
        const object = allocate(SIZE);
        if (object.isNull()) throw Error('banner allocation failed');
        object.writeByteArray(new Array(SIZE).fill(0));
        let state = 'owned';
        const owner = {
          pointer: object,
          dispose() {
            if (state !== 'owned') return;
            state = 'disposed';
            try { destroy(object); } finally { release(object); }
          },
          transfer() {
            if (state !== 'owned') throw Error('banner already released');
            state = 'transferred';
          }
        };
        try { hydrate(object, map); return owner; }
        catch (error) { owner.dispose(); throw error; }
      });
    }
    function string(pointer) {
      const tag = pointer.readU8();
      const length = tag & 1 ? pointer.add(8).readU64().toNumber() : tag >>> 1;
      if (!Number.isSafeInteger(length) || length < 0 || length > 262144) throw Error('invalid banner text length');
      return length ? (tag & 1 ? pointer.add(16).readPointer() : pointer.add(1)).readUtf8String(length) : '';
    }
    function snapshot(owner) {
      const p = owner.pointer;
      const start = p.add(0x18).readPointer();
      const end = p.add(0x20).readPointer();
      const bytes = end.sub(start).toInt32();
      if (bytes < 0 || bytes % 0x30 || bytes > 2 * 0x30) throw Error('unexpected price vector');
      const prices = [];
      for (let offset = 0; offset < bytes; offset += 0x30) {
        const price = start.add(offset);
        prices.push({consume_type: price.readS32(), count_type: price.add(4).readS32(),
          price: price.add(8).readS32(), button_image_path: string(price.add(0x10))});
      }
      return {id: p.add(0x30).readU32(), type: p.add(0x34).readS32(),
        name: string(p.add(0x38)), description: string(p.add(0x50)), prices};
    }
    function discoverStepOffset() {
      if (stepOffset !== null) return stepOffset;
      const marker = 0x13572468;
      const probe = {
        info: {id: 0x7fff0001, type: 2, name: 'Step layout probe',
          description: 'Temporary native-layout probe.', button_image_path: '',
          opened_at: 0, closed_at: 2147483647, step: marker,
          step_type: [], label_image: [], preview_image_path: ''},
        item: [], price_list: [{consume_type:1,consume_master_item_id:0,
          remain_limit_count:0,count_type:2,price:250,bonus_item_id:0}]
      };
      const owner = parse(probe);
      try {
        const candidates = [];
        for (let offset = 0; offset <= SIZE - 4; offset += 4)
          if (owner.pointer.add(offset).readU32() === marker) candidates.push(offset);
        if (candidates.length !== 1) throw Error('native Step-Up step offset is ambiguous');
        stepOffset = candidates[0];
        return stepOffset;
      } finally { owner.dispose(); }
    }
    function updateBanner(id, prices, step) {
      const p = liveBanners.get(id);
      if (!p || p.isNull() || p.add(0x30).readU32() !== id)
        throw Error('live native banner is unavailable');
      if (!Array.isArray(prices) || prices.length < 1 || prices.length > 2)
        throw Error('updated banner prices required');
      const requested = new Map();
      for (const row of prices) {
        if (!row || ![1,2].includes(row.count_type) || !Number.isInteger(row.price) ||
            row.price < 0 || row.price > 0x7fffffff || requested.has(row.count_type))
          throw Error('invalid updated banner price');
        requested.set(row.count_type, row.price);
      }
      const start = p.add(0x18).readPointer(), end = p.add(0x20).readPointer();
      const bytes = end.sub(start).toInt32();
      if (bytes < 0 || bytes % 0x30 || bytes > 2 * 0x30)
        throw Error('unexpected live price vector');
      const found = new Set();
      for (let offset = 0; offset < bytes; offset += 0x30) {
        const row = start.add(offset), countType = row.add(4).readS32();
        if (requested.has(countType)) {
          row.add(8).writeS32(requested.get(countType));
          found.add(countType);
        }
      }
      if (found.size !== requested.size) throw Error('native price option is missing');
      if (step !== undefined && step !== null) {
        if (!Number.isInteger(step) || step < 0 || step > 0x7fffffff)
          throw Error('invalid updated Step-Up step');
        const offset = discoverStepOffset();
        p.add(offset).writeU32(step);
        if (p.add(offset).readU32() !== step) throw Error('native Step-Up step write failed');
      }
      return snapshot({pointer:p});
    }
    function deliverList(gameApi, requestType, entries) {
      // Not called by the probe. Integration must invoke on the game's calling thread,
      // after its scene subscribes to the list event, and supply a validated profile.
      if (gameApi.isNull() || !Number.isInteger(requestType)) throw Error('invalid list target');
      // Live callers supply the scheduled rotation without a paging limit.
      // Keep a generous structural bound for malformed input.
      if (!Array.isArray(entries) || entries.length > 1024)
        throw Error('invalid banner count');
      const driver = gameApi.add(0x10).readPointer();
      if (driver.isNull() || !driver.readPointer().equals(base.add(0x2203158))) throw Error('expected DummyDriver');
      const ids = new Set();
      for (const entry of entries) {
        validate(entry);
        if (ids.has(entry.info.id)) throw Error('duplicate banner id');
        ids.add(entry.info.id);
      }
      const owners = [];
      try {
        for (const entry of entries) owners.push(parse(entry));
        const pointers = owners.length ? Memory.alloc(owners.length * 8) : ptr(0);
        owners.forEach((owner, index) => pointers.add(index * 8).writePointer(owner.pointer));
        const vector = Memory.alloc(24);
        vector.writePointer(pointers);
        vector.add(8).writePointer(pointers.add(owners.length * 8));
        vector.add(16).writePointer(pointers.add(owners.length * 8));
        const callback = Memory.alloc(24);
        callback.writeByteArray(new Array(24).fill(0));
        callback.add(8).writePointer(gameApi);
        callback.add(16).writeU32(requestType >>> 0);
        const success = Memory.alloc(1); success.writeU8(1);
        const locks = Memory.alloc(24); locks.writeByteArray(new Array(24).fill(0));
        // e25838 copies banner pointers into GameApi and later frees them. After
        // entering it, do not free on JS exception: ownership may already have moved.
        const pointersById = owners.map((owner,index) => [entries[index].info.id, owner.pointer]);
        owners.forEach(owner => owner.transfer());
        deliver(callback, vector, success, locks);
        liveBanners.clear();
        for (const [id,pointer] of pointersById) liveBanners.set(id,pointer);
        return entries.length;
      } finally { owners.forEach(owner => owner.dispose()); }
    }
    return {parse, snapshot, deliverList, updateBanner};
  }
  function selfTest(base, codec) {
    const adapter = create(base, codec);
    const fixture = {
      info: {id: 555001, type: 2, name: 'Personal Scout parser test',
        description: 'Temporary banner object; no gameplay or wallet changes.',
        button_image_path: 'codec-test-only.png', step_type: [], label_image: []},
      item: [], price_list: [
        {consume_type: 1, consume_master_item_id: 0, remain_limit_count: 0,
          count_type: 1, price: 25, bonus_item_id: 0},
        {consume_type: 1, consume_master_item_id: 0, remain_limit_count: 0,
          count_type: 2, price: 275, bonus_item_id: 0}
      ]
    };
    const owner = adapter.parse(fixture);
    try {
      const actual = adapter.snapshot(owner);
      if (actual.id !== fixture.info.id || actual.type !== 2 || actual.name !== fixture.info.name ||
          actual.description !== fixture.info.description || actual.prices.length !== 2 ||
          actual.prices.some((p, i) => p.count_type !== i + 1 || p.price !== fixture.price_list[i].price ||
            p.consume_type !== 1 || p.button_image_path !== fixture.info.button_image_path))
        throw Error('native banner round-trip mismatch');
    } finally { owner.dispose(); }
    return {event: 'native-banner-test', accepted: true, build: 555, gameplayChanged: false};
  }
  return Object.freeze({validate, create, selfTest});
})();
