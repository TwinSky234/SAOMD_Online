'use strict';
const assert=require('node:assert/strict');
const {installP44869PrivatePhoton}=require('../client/p44869_private_photon.js');
const CONFIG={appId:'9b037705-051b-4962-bb0a-0b18097520db',developmentAnonymous:true,
 nativeSha256:'76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'};
function fixture(badPrefix=false){
 const base=0x10000000,hooks=new Map(),memory=new Map(),calls=[];let next=0x80000000;
 const prefixes=new Map([[0xc9896c,'f657bda9f44f01a9fd7b02a9'],[0x15959ac,'ff0303d187770090841c0053'],
 [0xc8a300,'f85fbca9f65701a9f44f02a9'],[0xba3f5c,'e0030032c0035fd6f85fbca9'],
 [0x1596b50,'ffc302d1f76302a9977700d0'],[0x1596e84,'00200091865fcf1700200091'],
 [0x1596980,'ffc300d1627700f0f35300a9'],[0x159d9f0,'ff8300d1f37b00a9e10f00f9'],
 [0x15323f0,'fd7bbfa9fd030091a7020b94'],[0xc9d434,'e923bd6df44f01a9fd7b02a9'],
 [0xc8a284,'f44fbea9fd7b01a9fd430091']]);
 class Pointer {
   constructor(value){this.value=value;}
   add(n){return new Pointer(this.value+n);}
   equals(other){return this.value===other.value;}
   toString(){return this.value.toString(16);}
   toInt32(){return this.value|0;}
   readPointer(){return memory.get(this.value)||new Pointer(0);}
   readByteArray(n){return Buffer.from(badPrefix?'00'.repeat(n):prefixes.get(this.value-base),'hex');}
   writeByteArray(){}
 }
 const ptr=n=>new Pointer(n);
 const env={ptr,Process:{arch:'arm64',pointerSize:8,getModuleByName:()=>({base:ptr(base),size:0x3000000})},
   Memory:{alloc:n=>{const p=ptr(next);next+=n;return p;},allocUtf8String:s=>{const p=ptr(next++);p.text=s;return p;}},
   NativeFunction:function(address){return (...args)=>{
     calls.push(address.value-base);
     if(address.value-base===0x16eb394)args[0].text=args[1].text;
     if(address.value-base===0x15955bc)return 0;
     return 1;
   };},
   Interceptor:{attach:(address,callbacks)=>{hooks.set(address.value-base,callbacks);return{detach(){hooks.delete(address.value-base);}};}}
 };
 return {env,hooks,ptr,memory,base,calls};
}
assert.throws(()=>installP44869PrivatePhoton({...CONFIG,developmentAnonymous:false},fixture().env));
const bad=fixture(true);assert.throws(()=>installP44869PrivatePhoton(CONFIG,bad.env));assert.equal(bad.hooks.size,0);
const f=fixture();installP44869PrivatePhoton(CONFIG,f.env);
assert.equal(f.hooks.size,10);
function enter(rva,args,thread=1,ret=0){const ctx={threadId:thread,returnAddress:f.ptr(f.base+ret)};f.hooks.get(rva).onEnter.call(ctx,args);return ctx;}
function leave(rva,ctx,value=f.ptr(1)){const fn=f.hooks.get(rva).onLeave;if(fn)fn.call(ctx,value);}
const owner=f.ptr(0x60000000),client=owner.add(8);
const untouched=[client,f.ptr(0),f.ptr(20),f.ptr(30)];
const other=enter(0x15959ac,untouched,1,0xc8a148);leave(0x15959ac,other);
assert.equal(untouched[2].value,20); // Same native callsite alone is insufficient.
const party=enter(0xc9896c,[owner]);
const args=[client,owner,f.ptr(20),f.ptr(30)];
const ctor=enter(0x15959ac,args,1,0xc8a148);leave(0x15959ac,ctor);leave(0xc9896c,party);
assert.equal(args[2].text,CONFIG.appId);
f.memory.set(owner.value,f.ptr(f.base+0x2278718));
const wrapper=enter(0xc8a300,[owner]);
let replaced=false;const result={replace:p=>{assert.equal(p.value,0);replaced=true;}};
const wrong=enter(0xba3f5c,[],1,0xc8a338);leave(0xba3f5c,wrong,result);assert.equal(replaced,false);
const wrongThread=enter(0xba3f5c,[],2,0xc8a334);leave(0xba3f5c,wrongThread,result);assert.equal(replaced,false);
const correct=enter(0xba3f5c,[],1,0xc8a334);leave(0xba3f5c,correct,result);assert.equal(replaced,true);
leave(0xc8a300,wrapper);replaced=false;
const outside=enter(0xba3f5c,[],1,0xc8a334);leave(0xba3f5c,outside,result);assert.equal(replaced,false);
const authArgs=[client,f.ptr(123),f.ptr(124),f.ptr(125),f.ptr(1)];
enter(0x1596b50,authArgs);
assert.notEqual(authArgs[1].value,123);assert.equal(authArgs[3].text,'ns.photonengine.io:5058');assert.equal(authArgs[4].value,0);
const unrelated=[f.ptr(999),f.ptr(123),f.ptr(124),f.ptr(125),f.ptr(1)];enter(0x1596b50,unrelated);
assert.equal(unrelated[1].value,123);assert.equal(unrelated[3].value,125);
let render=enter(0x15323f0,[]);leave(0x15323f0,render);
assert.equal(f.calls.filter(x=>x===0xc9d434).length,0);
enter(0x159d9f0,[client],1,0x159f1b4);
render=enter(0x15323f0,[]);leave(0x15323f0,render);
assert.equal(f.calls.filter(x=>x===0xc8a300).length,0);
assert.equal(f.calls.filter(x=>x===0xc8a284).length,1);
assert.equal(f.calls.filter(x=>x===0xc9d434).length,0);
render=enter(0x15323f0,[]);enter(0xc9d434,[owner]);leave(0x15323f0,render);
assert.equal(f.calls.filter(x=>x===0xc8a300).length,0);
assert.equal(f.calls.filter(x=>x===0xc9d434).length,0); // Never invoke complex game updates through NativeFunction.
enter(0x1596980,[client]);
const retired=[client,f.ptr(123),f.ptr(124),f.ptr(125),f.ptr(1)];enter(0x1596b50,retired);
assert.equal(retired[1].value,123);assert.equal(retired[3].value,125);
console.log('PASS: adapter guards, Party-only constructor, thread/callsite-scoped gate, private endpoint, historical auth removal, unrelated client isolation');
