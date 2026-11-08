import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../client/scout_preview.js',import.meta.url),'utf8').replaceAll('\r\n','\n');
test('tutorial type 4 forwards original before paid-list adapter; other requests continue',()=>{
  const start=source.indexOf('      const originalTutorialList =');
  const end=source.indexOf('        if (playerState && !stateAttempted)',start);
  assert.ok(start>0&&end>start);
  const fragment=source.slice(start,end)+" paid.push(requestType); }, 'void', ['pointer','int']));";
  const calls=[],paid=[],events=[];let callback;
  vm.runInNewContext(fragment,{base:{add:offset=>offset},
    NativeFunction:function(address,result,args){assert.equal(address,0xdecce0);return (...args)=>calls.push(args);},
    NativeCallback:function(fn){return fn;},replace:(address,fn)=>{callback=fn;},
    diag:event=>events.push(event),paid});
  const api={};callback(api,4);assert.deepEqual(calls,[[api,4]]);assert.deepEqual(paid,[]);
  callback(api,0);callback(api,2);assert.deepEqual(paid,[0,2]);
  assert.deepEqual(events,['scout-original-tutorial-type4-forwarded']);
});

test('tutorial draw route 4 forwards original with exact arguments and never enters paid handler',()=>{
  const start=source.indexOf('      const originalTutorialDraw =');
  // Isolate the route guard before the existing paid-draw body.
  const marker='          return;\n        }';
  const stop=source.indexOf(marker,start)+marker.length;
  assert.ok(start>0&&stop>start);
  const fragment=source.slice(start,stop)+" paid.push(route); }, 'void', ['pointer','int','int','int','int','int','pointer']));";
  const calls=[],paid=[],events=[];let callback;
  vm.runInNewContext(fragment,{base:{add:offset=>offset},
    NativeFunction:function(address){assert.equal(address,0xded2d8);return (...args)=>calls.push(args);},
    NativeCallback:function(fn){return fn;},replace:(address,fn)=>{callback=fn;},
    diag:event=>events.push(event),paid});
  const api={},numbers={};callback(api,4005,1,4,0,0,numbers);
  assert.deepEqual(calls,[[api,4005,1,4,0,0,numbers]]);assert.deepEqual(paid,[]);
  callback(api,4005,1,0,0,0,numbers);assert.deepEqual(paid,[0]);
  assert.deepEqual(events,['scout-original-tutorial-draw-forwarded']);
});

test('enabled reconstruction handles tutorial list and draw without touching original or paid paths',()=>{
 for(const which of ['List','Draw']){
  const start=source.indexOf('      const originalTutorial'+which+' =');
  const marker='          return;\n        }',stop=source.indexOf(marker,start)+marker.length;
  const paid=[],original=[],handled=[];let cb;
  const context={base:{add:x=>x},adapter:{},bannerImages:{},
   SAOMDTutorialScout:{list:(...args)=>{handled.push(args);return true;},draw:(...args)=>{handled.push(args);return true;}},
   NativeFunction:function(){return (...args)=>original.push(args);},NativeCallback:function(fn){return fn;},
   replace:(_at,fn)=>{cb=fn;},diag:()=>{},paid};
  vm.runInNewContext(source.slice(start,stop)+" paid.push(1); },'void',[]));",context);
  if(which==='List')cb({},4);else cb({},4005,1,4,0,0,{});
  assert.equal(handled.length,1);assert.deepEqual(original,[]);assert.deepEqual(paid,[]);
 }
});

test('registered Scout hides Dream Stage and shows an empty rotation when no scheduled Scout is available',()=>{
  const start=source.indexOf('      const originalTutorialList =');
  const end=source.indexOf("      }, 'void', ['pointer', 'int']));",start);
  assert.ok(start>0&&end>start);
  const defaultBanner={info:{id:555001}}, scheduled={info:{id:600025}};
  for(const [entries,expected,error] of [
    [[defaultBanner,scheduled],[600025],null],
    [[defaultBanner],[],null],
    [[defaultBanner],[],new Error('unavailable')],
  ]){
    let callback;
    const calls=[];
    vm.runInNewContext(source.slice(start,end)+" }, 'void', ['pointer','int']));",{
      base:{add:offset=>offset}, NativeFunction:function(){return ()=>{};}, NativeCallback:function(fn){return fn;},
      replace:(_address,fn)=>{callback=fn;}, playerState:null, bannerImages:null,
      live:{bannerEntries:()=>entries,refreshAsync:(_api,done)=>done(error)},
      SAOMDR5RegisteredScoutMode:true, diag:()=>{}, send:()=>{},
      adapter:{deliverList:(_api,_type,rows)=>{calls.push(Array.from(rows,row=>row.info.id));return rows.length;}},
    });
    callback({},2);
    assert.deepEqual(calls,[expected]);
  }
});
