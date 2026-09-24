const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/native_lottery.js'), 'utf8');
function fixture() {return {info:{id:555001,type:2,name:'Test',description:'Test',button_image_path:''},
  price_list:[{consume_type:1,count_type:1,price:25,consume_master_item_id:0,remain_limit_count:0,bonus_item_id:0}]};}
function setup(fail = false) {
  const calls = [];
  const pointer = {isNull(){return false},writeByteArray(){}};
  const context = {
    NativeFunction:function(address) {
      return (...args) => {
        calls.push(address);
        if (address === 0x97aeb0) return pointer;
        if (address === 0xc5e14c && fail) throw Error('hydrate failed');
      };
    }
  };
  vm.createContext(context); vm.runInContext(source, context);
  const api = context.SAOMDNativeLottery;
  const codec = {withMap(entry, fn){return fn(pointer)}};
  return {api, adapter:api.create({add(n){return n}}, codec),calls};
}
test('temporary banner cleanup happens exactly once', () => {
  const {adapter,calls} = setup();
  const owner = adapter.parse(fixture()); owner.dispose(); owner.dispose();
  assert.equal(calls.filter(x => x === 0xc3ec34).length, 1);
  assert.equal(calls.filter(x => x === 0x97bf60).length, 1);
});
test('hydrate failure releases partially built banner', () => {
  const {adapter,calls} = setup(true);
  assert.throws(() => adapter.parse(fixture()), /hydrate failed/);
  assert.equal(calls.filter(x => x === 0xc3ec34).length, 1);
  assert.equal(calls.filter(x => x === 0x97bf60).length, 1);
});
test('transferred banner is not freed by the adapter', () => {
  const {adapter,calls} = setup();
  const owner = adapter.parse(fixture()); owner.transfer(); owner.dispose();
  assert(!calls.includes(0x97bf60));
  assert.throws(() => owner.transfer(), /already released/);
});
test('invalid prices and equipment type are rejected before native allocation', () => {
  const {adapter,calls} = setup();
  let entry = fixture(); entry.info.type = 1;
  assert.throws(() => adapter.parse(entry), /type 2/);
  entry = fixture(); entry.price_list.push({...entry.price_list[0]});
  assert.throws(() => adapter.parse(entry), /duplicate/);
  entry = fixture(); entry.price_list[0].price = -25;
  assert.throws(() => adapter.parse(entry), /invalid price/);
  assert.equal(calls.length, 0);
});
