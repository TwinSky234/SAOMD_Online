/* Build-555 ARM64 JSON -> cocos2d::Value adapter. Call only after text verification.
 * Owns temporary values; never calls gameplay, transport, or inventory methods.
 */
'use strict';
globalThis.SAOMDNativeCodec = (() => {
  const MAX_JSON = 262144;
  function create(base) {
    const thunk = Memory.alloc(Process.pageSize);
    Memory.patchCode(thunk, 64, code => {
      const writer = new Arm64Writer(code, {pc: thunk});
      // Non-trivial C++ return value uses x8, not an ordinary C struct return.
      writer.putMovRegReg('x8', 'x2');
      writer.putLdrRegAddress('x16', base.add(0xfc0300));
      writer.putBrReg('x16');
      writer.flush();
    });
    if (!Memory.protect(thunk, Process.pageSize, 'r-x')) throw Error('codec thunk protection failed');
    const parse = new NativeFunction(thunk, 'void', ['pointer', 'pointer', 'pointer']);
    const destroy = new NativeFunction(base.add(0x18103b0), 'void', ['pointer']);
    const getInt = new NativeFunction(base.add(0xfcff30), 'int', ['pointer', 'pointer', 'int']);
    const getUint = new NativeFunction(base.add(0xfcff70), 'uint', ['pointer', 'pointer', 'uint']);
    const getBool = new NativeFunction(base.add(0xfd0194), 'bool', ['pointer', 'pointer', 'bool']);
    const getMap = new NativeFunction(base.add(0xfd020c), 'pointer', ['pointer', 'pointer']);
    const getList = new NativeFunction(base.add(0xfd01d4), 'pointer', ['pointer', 'pointer']);

    function string(ascii) {
      if (typeof ascii !== 'string' || !/^[\x01-\x7f]*$/.test(ascii) || ascii.length > MAX_JSON)
        throw Error('codec expects bounded ASCII text');
      const object = Memory.alloc(24);
      object.writeByteArray(new Array(24).fill(0));
      let backing = null;
      if (ascii.length <= 22) {
        object.writeU8(ascii.length * 2);
        object.add(1).writeUtf8String(ascii);
      } else {
        backing = Memory.allocUtf8String(ascii);
        object.writeU64(Math.ceil((ascii.length + 1) / 16) * 16 + 1);
        object.add(8).writeU64(ascii.length);
        object.add(16).writePointer(backing);
      }
      // Keep backing alive until the native call returns. Native code only borrows it.
      return {object, backing};
    }
    function withMapJson(json, action) {
      const input = string(json);
      const valid = Memory.alloc(1); valid.writeU8(0);
      const value = Memory.alloc(16); value.writeByteArray(new Array(16).fill(0));
      parse(input.object, valid, value);
      try {
        if (valid.readU8() !== 1) throw Error('native JSON parser rejected input');
        if (value.add(8).readU32() !== 11) throw Error('native response root must be a map');
        const map = value.readPointer();
        if (map.isNull()) throw Error('native map is null');
        const result = action(map);
        if (result && typeof result.then === 'function') throw Error('native map callback must be synchronous');
        return result;
      } finally {
        destroy(value);
        // This reference intentionally spans parse and cleanup.
        void input.backing;
      }
    }
    function withMap(body, action) {
      const json = JSON.stringify(body);
      if (typeof json !== 'string') throw Error('JSON response required');
      return withMapJson(json.replace(/[\u007f-\uffff]/g,
        c => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0')), action);
    }
    function field(fn, map, key, fallback) {
      const name = string(key);
      return fallback === undefined ? fn(map, name.object) : fn(map, name.object, fallback);
    }
    return {
      thunk, withMap, withMapJson,
      int: (map, key, fallback = 0) => field(getInt, map, key, fallback),
      uint: (map, key, fallback = 0) => field(getUint, map, key, fallback),
      bool: (map, key, fallback = false) => Boolean(field(getBool, map, key, fallback ? 1 : 0)),
      map: (map, key) => field(getMap, map, key),
      listLength(map, key) {
        const list = field(getList, map, key);
        const bytes = list.add(8).readPointer().sub(list.readPointer()).toInt32();
        if (bytes < 0 || bytes % 16 !== 0 || bytes > MAX_JSON * 16) throw Error('invalid native list extent');
        return bytes / 16;
      }
    };
  }
  function selfTest(base) {
    function step(label, fn) {
      try { return fn(); }
      catch (error) { throw Error(label + ': ' + error.message); }
    }
    function check(label, fn, expected) {
      step(label, () => { if (fn() !== expected) throw Error('value mismatch'); });
    }
    const codec = step('create-codec', () => create(base));
    const fixture = {
      info: {id: 4000000000, type: -7, name: 'Scout \u30c6\u30b9\u30c8'},
      lottery_list: [{info: {id: 555001}}], function_lock: [],
      is_new: true, remain_resource: 1234
    };
    step('decode-fixture', () => codec.withMap(fixture, root => {
      const info = step('info-map', () => codec.map(root, 'info'));
      check('unsigned-id', () => codec.uint(info, 'id'), 4000000000);
      check('signed-type', () => codec.int(info, 'type'), -7);
      check('boolean', () => codec.bool(root, 'is_new'), true);
      check('boolean-default-true', () => codec.bool(root, 'missing_bool', true), true);
      check('boolean-default-false', () => codec.bool(root, 'missing_bool'), false);
      check('resource', () => codec.int(root, 'remain_resource'), 1234);
      check('lottery-list', () => codec.listLength(root, 'lottery_list'), 1);
      check('function-lock', () => codec.listLength(root, 'function_lock'), 0);
      check('missing-integer', () => codec.int(root, 'absent', 73), 73);
    }));
    let rejected = false;
    try { codec.withMapJson('{', () => { throw Error('invalid JSON reached callback'); }); }
    catch (error) { rejected = error.message === 'native JSON parser rejected input'; }
    if (!rejected) throw Error('invalid JSON was not rejected');
    return {event: 'native-codec-test', accepted: true, build: 555, gameplayChanged: false};
  }
  return Object.freeze({create, selfTest});
})();
