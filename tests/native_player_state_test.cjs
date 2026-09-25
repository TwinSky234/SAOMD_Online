const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/native_player_state.js'), 'utf8');
function setup() {
  const memory = new Map();
  class Pointer {
    constructor(n) {this.n = n}
    add(n) {return new Pointer(this.n + n)}
    sub(p) {return new Pointer(this.n - p.n)}
    toInt32() {return this.n | 0}
    compare(p) {return Math.sign(this.n - p.n)}
    equals(p) {return this.n === p.n}
    isNull() {return this.n === 0}
    readPointer() {return new Pointer(memory.get(this.n) || 0)}
    readS32() {return memory.get(this.n) || 0}
  }
  const api = new Pointer(0x10000);
  memory.set(0x10010, 0x20000); memory.set(0x20000, 0x2203158);
  memory.set(0x100e0, 0x30000); memory.set(0x100e8, 0x30010);
  memory.set(0x10620, 1000);
  for (let i = 0; i < 2; i++) {
    const p = 0x40000 + i * 0x1000;
    memory.set(0x30000 + i * 8, p);
    memory.set(p + 0x10, i + 1); memory.set(p + 0x18, 100 + i); memory.set(p + 0x70, 100);
  }
  const sandbox = {NativeFunction: function(address) {
    assert([0xb2c9d0, 0xb2d224].includes(address.n));
    return p => memory.get(p.n);
  }};
  vm.createContext(sandbox); vm.runInContext(source, sandbox);
  return {memory, api, capture:sandbox.SAOMDNativePlayerState.create(new Pointer(0)).capture};
}
test('capture returns every local identity and level without modifying memory', () => {
  const {memory, api, capture} = setup(), before = [...memory];
  const state = capture(api);
  assert.equal(state.complete, true); assert.equal(state.count, 2);
  assert.equal(state.gameApiDiamonds, 1000);
  assert.deepEqual(JSON.parse(JSON.stringify(state.characters)), [
    {id:1, master_character_id:100, level:100}, {id:2, master_character_id:101, level:100}
  ]);
  assert.deepEqual([...memory], before);
});
test('ambiguous IDs and masters reject the snapshot', () => {
  for (const [address, value] of [[0x41010, 1], [0x41018, 100]]) {
    const {memory, api, capture} = setup(); memory.set(address, value);
    assert.throws(() => capture(api), /duplicate/);
  }
});
test('invalid vector, null rows, wrong driver and bad level fail closed', () => {
  for (const [address, value] of [[0x100e8, 0x30000], [0x100e8, 0x30011],
    [0x100e8, 0x40000], [0x30000, 0], [0x20000, 123], [0x40070, 0]]) {
    const {memory, api, capture} = setup(); memory.set(address, value);
    assert.throws(() => capture(api));
  }
});
