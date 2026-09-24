const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(require('node:path').join(__dirname, '../client/scout_probe.js'), 'utf8');
function context(accepted = false, codec) {
  const events = [], hooks = [];
  const pointer = {add() {return this}, readByteArray() {return new ArrayBuffer(0)}};
  const sandbox = {
    SAOMDNativeCodec: codec,
    send(message) {events.push(message)},
    recv(_, fn) {return {wait() {fn({accepted})}}},
    Process: {arch:'arm64',pointerSize:8,attachModuleObserver(callbacks) {callbacks.onAdded({name:'libcocos2dcpp.so',base:pointer});return {}}},
    Interceptor:{attach(_, callbacks){hooks.push(callbacks);return {detach(){}}}}
  };
  vm.createContext(sandbox); vm.runInContext(source, sandbox);
  return {sandbox,events,hooks};
}
test('wrong executable hash installs no hooks', () => {
  const result = context(false);
  assert.equal(result.hooks.length, 0);
  assert(result.events.some(x => x.event === 'fingerprint-rejected'));
});
test('probe excludes unrelated, absolute and malformed routes', () => {
  const {sandbox} = context();
  for (const route of ['https://example.com/lottery/draw','payment/buy','lottery/draw?token=secret','lottery/draw/../purchase']) {
    assert.equal(vm.runInContext(`scoutRoute(${JSON.stringify(route)})`, sandbox), false);
  }
  assert.equal(vm.runInContext('scoutRoute("lottery/active-list/101")', sandbox), true);
});
test('payload shape drops credentials and never emits primitive values', () => {
  const {sandbox} = context();
  const result = vm.runInContext('JSON.stringify(shape({token:"secret",items:[{name:"Kirito",id:123,password:"secret"}],balance:10000}))', sandbox);
  assert(!result.includes('secret')); assert(!result.includes('Kirito')); assert(!result.includes('123')); assert(!result.includes('10000'));
  assert(result.includes('number'));
});

test('native codec never runs before a successful fingerprint verdict', () => {
  let called = 0;
  const codec = {selfTest() {called++; return {event:'native-codec-test',accepted:true};}};
  context(false, codec);
  assert.equal(called, 0);
  const verified = context(true, codec);
  assert.equal(called, 1);
  assert(verified.events.findIndex(e => e.event === 'verify-text') < verified.events.findIndex(e => e.event === 'native-codec-test'));
  assert(verified.events.some(e => e.event === 'probe-ready'));
});
test('native codec failure is reported and no gameplay hooks are installed', () => {
  const result = context(true, {selfTest() {throw Error('field mismatch');}});
  assert.equal(result.hooks.length, 0);
  assert(result.events.some(e => e.event === 'native-codec-test' && e.accepted === false));
  assert(!result.events.some(e => e.event === 'probe-ready'));
});
