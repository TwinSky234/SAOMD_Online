const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/native_scout_result.js'), 'utf8');
function setup(failCopy = 0) {
  const bytes = Buffer.alloc(65536), maps = new Map(), allocations = new Set();
  let next = 256, copies = 0, destroys = 0;
  class Pointer {
    constructor(n) {this.n = n}
    add(n) {return new Pointer(this.n + n)}
    sub(p) {return new Pointer(this.n - p.n)}
    toInt32() {return this.n | 0}
    isNull() {return this.n === 0}
    writeByteArray(a) {bytes.set(a, this.n)}
    readPointer() {return new Pointer(Number(bytes.readBigUInt64LE(this.n)))}
    writePointer(p) {bytes.writeBigUInt64LE(BigInt(p.n), this.n)}
    writeU32(n) {bytes.writeUInt32LE(n, this.n)}
    writeS32(n) {bytes.writeInt32LE(n, this.n)}
    writeU8(n) {bytes[this.n] = n}
    readU32() {return bytes.readUInt32LE(this.n)}
    readS32() {return bytes.readInt32LE(this.n)}
    readU8() {return bytes[this.n]}
  }
  const alloc = n => {const p = new Pointer(next); next += n + 16; return p};
  const codec = {
    withMap(item, fn) {
      const map = alloc(40); maps.set(map.n, {...item});
      try {return fn(map)} finally {maps.delete(map.n)}
    },
    int(map, key) {return maps.get(map.n)[key]},
    uint(map, key) {return maps.get(map.n)[key]}
  };
  const sandbox = {Memory: {alloc}, NativeFunction: function(address) {
    if (address === 0x97aeb0) return n => {const p = alloc(n); allocations.add(p.n); return p};
    if (address === 0xb0c230) return (target, source) => {
      if (++copies === failCopy) throw Error('copy failed');
      maps.set(target.n, {...maps.get(source.n)});
    };
    if (address === 0xc04328) return vector => {
      destroys++;
      const start = vector.readPointer().n, end = vector.add(8).readPointer().n;
      for (let n = start; n < end; n += 0x58) maps.delete(n + 0x28);
      allocations.delete(start);
    };
    throw Error('unexpected native function');
  }};
  vm.createContext(sandbox); vm.runInContext(source, sandbox);
  return {api: sandbox.SAOMDNativeScoutResult, base: {add: n => n}, codec,
    maps, allocations, destroyed: () => destroys};
}
function fixture() {return {master_data_id: 123, user_data_id: 555, id: 555,
  master_character_id: 123, level: 1, character_replace_item_id: 0, item_type: 1,
  amount: 1, total: 1, animation_rarity: 4, replace_item_amount: 0,
  is_new: true, is_evolution: false};}
test('one and eleven records retain independent maps and free all owned allocations', () => {
  const s = setup();
  const result = s.api.selfTest(s.base, s.codec);
  assert.equal(result.accepted, true);
  assert.equal(s.destroyed(), 2);
  assert.equal(s.maps.size, 0); assert.equal(s.allocations.size, 0);
});
test('partial construction failure cleans prior records and the allocation', () => {
  const s = setup(2);
  assert.throws(() => s.api.create(s.base, s.codec).parse(Array.from({length: 11}, fixture)), /copy failed/);
  assert.equal(s.destroyed(), 1);
  assert.equal(s.maps.size, 0); assert.equal(s.allocations.size, 0);
});
test('disposal is idempotent and snapshots reject use after disposal', () => {
  const s = setup(); const owner = s.api.create(s.base, s.codec).parse([fixture()]);
  owner.dispose(); owner.dispose();
  assert.equal(s.destroyed(), 1);
  assert.throws(() => owner.snapshot(), /disposed/);
});
test('invalid identities, integer ranges and flags fail before allocation', () => {
  const s = setup(), adapter = s.api.create(s.base, s.codec);
  for (const patch of [{id: 9}, {level: 0}, {user_data_id: -1}, {item_type: 2 ** 32}, {is_new: 1}])
    assert.throws(() => adapter.parse([{...fixture(), ...patch}]));
  assert.throws(() => adapter.parse([]));
  assert.equal(s.allocations.size, 0); assert.equal(s.destroyed(), 0);
});

test('presentation alias changes only animation-facing user_data_id and retains real result id', () => {
  const s = setup(), adapter = s.api.create(s.base, s.codec);
  const owner = adapter.parsePresentation([fixture()], 1);
  const row = owner.snapshot()[0];
  assert.equal(row.user_data_id, 1);
  assert.equal(row.id, 555);
  assert.equal(row.master_data_id, 123);
  assert.equal(row.master_character_id, 123);
  assert.equal(row.is_new, true);
  owner.dispose();
  assert.equal(s.destroyed(), 1);
});
