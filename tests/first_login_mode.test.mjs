import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../client/experimental/first_login_mode.js',import.meta.url),'utf8');

function run({instruction=0x97ef7a88,manifest=0x97ed4326,name=0x97ffffc5,asset=0xaa1403e0,diagnostic=-1,far=false}={}) {
  const base=0x10000000n,at=base+0xfc553cn,thunk=far?0x90000000n:0x11000000n;
  const manifestAt=base+0x10532c4n;
  const nameAt=base+0xe8e280n;
  const assetAt=base+0x1053b74n;
  const extra=[[base+0x1054004n,0x94000370,192n],[base+0x10546fcn,0x941a7c12,256n],[base+0x16fdca0n,0x97ffcf37,320n],[base+0xe386ecn,0xa9400aa1,384n]];
  const sites=[[at,instruction,0n],[manifestAt,manifest,0n],[nameAt,name,64n],[assetAt,asset,128n],...extra];
  const values=new Map(sites.map(([a,w],i)=>[a,i===diagnostic?0:w])),writes=[],nativeInstructions=[];
  class Pointer {
    constructor(value){this.value=BigInt(value);}
    add(n){return new Pointer(this.value+BigInt(n));}
    sub(other){return new Pointer(this.value-other.value);}
    toInt32(){return Number(BigInt.asIntN(32,this.value));}
    equals(other){return this.value===other.value;}
    readU32(){return values.get(this.value)??0;}
    writeU32(value){values.set(this.value,value);}
  }
  const context={
    NativeFunction:function(){return ()=>1;},
    Process:{arch:'arm64',pointerSize:8,pageSize:4096,getModuleByName(name){
      return name==='libcocos2dcpp.so'?{base:new Pointer(base)}:{getExportByName:()=>new Pointer(0x80000000n)};
    }},
    Module:{getGlobalExportByName:()=>new Pointer(1n)},
    Memory:{allocUtf8String:s=>s,alloc:()=>new Pointer(thunk),protect:()=>true,
      patchCode(pointer,size,callback){writes.push({pointer:pointer.value,size});callback(pointer);}},
    Arm64Writer:class{putLdrRegAddress(){}putBrReg(){}putBlrReg(){}putInstruction(word){nativeInstructions.push(word);}flush(){}}
  };
  vm.runInNewContext(source,context);
  return {context,values,writes,at,manifestAt,nameAt,assetAt,thunk,nativeInstructions,sites};
}

test('only the verified tutorial-check instruction is redirected',()=>{
  const r=run();assert.ok(r.context.SAOMDOriginalFirstLoginNative);
  assert.deepEqual(r.writes.filter(x=>x.size===4),r.sites.map(([at])=>({pointer:at,size:4})));
  for(const [at,,slot] of r.sites){
  const instruction=r.values.get(at);
  assert.equal(instruction>>>26,0x25); // AArch64 BL, no JavaScript callback
  let delta=instruction&0x03ffffff;if(delta&0x02000000)delta-=0x04000000;
  assert.equal(at+BigInt(delta*4),r.thunk+slot);
  }
});
test('each changed asset reader/diagnostic callsite rejects the entire candidate',()=>{
  for(const diagnostic of [4,5,6,7])assert.equal(run({diagnostic}).writes.length,0);
});
test('a changed game instruction prevents all patches',()=>{
  const r=run({instruction:0});assert.equal(r.writes.length,0);
  assert.equal(r.context.SAOMDOriginalFirstLoginNative,undefined);
});
test('an unreachable thunk leaves the original game instruction intact',()=>{
  const r=run({far:true});assert.equal(r.values.get(r.at),0x97ef7a88);
  assert.equal(r.context.SAOMDOriginalFirstLoginNative,undefined);
});
test('a changed manifest loader prevents both startup patches',()=>{
  const r=run({manifest:0});assert.equal(r.writes.length,0);
  assert.equal(r.values.get(r.at),0x97ef7a88);
});
test('a changed name factory prevents every startup patch',()=>{
  const r=run({name:0});assert.equal(r.writes.length,0);
});
test('a changed URL-construction instruction prevents every startup patch',()=>{
  const r=run({asset:0});assert.equal(r.writes.length,0);
});
test('URL thunk preserves LR and updates the two original URL registers',()=>{
  const r=run();assert.deepEqual(r.nativeInstructions,[0xa9bf7bfd,0xaa1403e0,0xaa0003f4,0xa8c17bfd,0xd65f03c0,0xa9bf7be0,0xaa1503e0,0xa9400801,0xa8c17be0,0xd65f03c0]);
});
