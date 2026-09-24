const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/native_codec.js'), 'utf8');
test('boolean fallback crosses native boundary as integer and result returns boolean', () => {
  const calls = [];
  const pointer = {add() {return this}, writeByteArray() {}, writeU8() {}, writeUtf8String() {}};
  const sandbox = {
    Process: {pageSize: 4096},
    Memory: {alloc() {return pointer}, patchCode(p, n, fn) {fn(pointer)}, protect() {return true}},
    Arm64Writer: function() {return {putMovRegReg(){},putLdrRegAddress(){},putBrReg(){},flush(){}}},
    NativeFunction: function(p, ret, args) {
      if (ret !== 'bool') return () => {};
      return (map, key, fallback) => {
        if (!Number.isInteger(fallback)) throw Error('expected an integer');
        calls.push(fallback);
        return fallback;
      };
    }
  };
  vm.createContext(sandbox); vm.runInContext(source, sandbox);
  const codec = sandbox.SAOMDNativeCodec.create(pointer);
  assert.equal(codec.bool(pointer, 'missing'), false);
  assert.equal(codec.bool(pointer, 'missing', true), true);
  assert.deepEqual(calls, [0, 1]);
});
