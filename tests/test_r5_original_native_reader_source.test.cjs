'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const source=fs.readFileSync(path.join(__dirname,'../client/r5_original_native_reader_source.js'),'utf8');
const normalized=source.replace(/\/\*[\s\S]*?\*\//g,'').replace(/\/\/[^\n]*/g,'');
test('correct original native local+0x10 versus master=readMaster(+0x18) derivation',()=>{
 assert.match(source,/original\.add\(0x10\)\.readS32\(\)/);
 assert.match(source,/readMaster\(original\.add\(0x18\)\)/);
 assert.match(source,/0x00b2c9d0/);
 assert.doesNotMatch(normalized,/masterCharacterId\s*=\s*original\.add\(0x10\)/);
});
test('two exact original Level return-to-setter candidate sites pinned to their own six words',()=>{
 for(const r of ['0x011aed2c','0x011aed30','0x011aed34','0x011aed40',
   '0x011af8d0','0x011af8d4','0x011af8d8','0x011af8e4',
   '0x2a0003e1','0x97f9c7d1','0x97f9c4e8'])assert.ok(source.includes(r),r);
 assert.match(source,/guardLevelSites\(base\)/);
});
test('only result register x0 is overlaid, no global roster/native character object memory writes',()=>{
 assert.match(normalized,/this\.context\.x0=ptr\(entry\.authoritativeLevel\)/);
 assert.doesNotMatch(normalized,/writeU32|writeS32|writePointer|writeByteArray|Memory\.protect|Interceptor\.replace/);
});
test('Level substitution checks local ID, exact pointer and server-authenticated snapshot',()=>{
 assert.match(normalized,/index\.byLocalId\.get\(localId\)/);
 assert.match(normalized,/original\.equals\(entry\.pointer\)/);
 assert.match(normalized,/snapshot\.originalV05aVerifierPassed!==true/);
});
test('no backend network request, Scout transaction or shared GameApi vector patch',()=>{
 assert.doesNotMatch(normalized,/XMLHttpRequest|fetch\s*\(|\/v1\/party|\/v1\/favorite|authorization|\.add\(0xe0\)\.write/gi);
});
