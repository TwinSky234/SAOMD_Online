const {test} = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../client/scout_result_preview.js'), 'utf8');
function setup() {
  const memory = new Map(), events = []; let next = 4096, freed = 0, emitted = 0;
  class P {
    constructor(n){this.n=n} add(n){return new P(this.n+n)}
    writeByteArray(){} writeS32(n){memory.set(this.n,n)} writeU32(n){memory.set(this.n,n)}
    writeU64(n){memory.set(this.n,n)} writePointer(p){memory.set(this.n,p)}
    readPointer(){return memory.get(this.n)}
  }
  const alloc = n => {const p=new P(next);next+=n+16;return p};
  const snapshot={gameApiDiamonds:0,characters:[{id:142,master_character_id:12001,level:80}]};
  const context={ptr:n=>new P(n),send:e=>events.push(e),
    Memory:{alloc,allocUtf8String:s=>alloc(s.length+1)},
    SAOMDNativeCodec:{create:()=>({})},
    SAOMDNativePlayerState:{create:()=>({capture:()=>snapshot})},
    SAOMDNativeScoutResult:{create:()=>({parse:items=>{
      assert.equal(items.length,1); assert.equal(items[0].level,80); assert.equal(items[0].is_new,false);
      assert.equal(items[0].master_data_id,12001);
      assert.equal(items[0].character_replace_item_id,2003);
      assert.equal(items[0].replace_item_amount,1);
      assert.equal(items[0].animation_rarity,2);
      const vector=alloc(24); [0,8,16].forEach((o,i)=>vector.add(o).writePointer(new P(9000+i*88)));
      return {vector,dispose(){freed++}};
    }})},
    NativeFunction:function(address){
      assert.equal(address,0xdd8f04);
      return (unused,name,result,success,deferred,message,status)=>{
        assert.equal(freed,0);assert.equal(success,1);assert.equal(deferred,0);assert.equal(status,0);
        assert.equal(memory.get(result.n+0x20),0);
        assert.equal(memory.get(result.n+0x28),555001);
        assert.equal(memory.get(result.n+0x2c),1);
        emitted++;
      };
    }};
  vm.createContext(context);vm.runInContext(source,context);
  return {preview:context.SAOMDScoutResultPreview.create({add:n=>n}),events,
    freed:()=>freed,emitted:()=>emitted,snapshot};
}
test('fixture emits one synchronous UI event and disposes records afterwards',()=>{
  const s=setup();s.preview.run({},555001,1,2,0,0,0);
  assert.equal(s.emitted(),1);assert.equal(s.freed(),1);
  assert.equal(s.events.at(-1).identitiesLevelsAndWalletUnchanged,true);
  assert.throws(()=>s.preview.run({},555001,1,2,0,0,0),/one result/);
});
test('unsupported request or absent fixture never emits a result',()=>{
  const s=setup();
  assert.throws(()=>s.preview.run({},555001,2,2,0,0,0),/single/);
  s.snapshot.characters=[];
  assert.throws(()=>s.preview.run({},555001,1,2,0,0,0),/missing/);
  assert.equal(s.emitted(),0);assert.equal(s.freed(),0);
});
