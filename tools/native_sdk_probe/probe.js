'use strict';
// Runs only in a new empty Android package. No game boot script, JNI_OnLoad,
// game scenes, account credentials, database API, or original endpoints.
const keep=[];
let logWrite=null;
function log(event,fields={}) {
  if(!logWrite)logWrite=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
  logWrite(4,Memory.allocUtf8String('SAOMD_NATIVE_SDK'),Memory.allocUtf8String(JSON.stringify({event,...fields})));
}
function run(){
  if(Process.arch!=='arm64')throw Error('ARM64 only');
  const m=Process.getModuleByName('libcocos2dcpp.so');keep.push(m);
  function fn(rva,ret,args){return new NativeFunction(m.base.add(rva),ret,args);}
  const ctor=fn(0x15959ac,'void',['pointer','pointer','pointer','pointer','uchar','bool','bool']);
  const jctor=fn(0x16eb394,'void',['pointer','pointer']);
  const authctor=fn(0x1593288,'void',['pointer']);
  const connect=fn(0x1596b50,'bool',['pointer','pointer','pointer','pointer','uchar']);
  const service=fn(0x1596e84,'void',['pointer','bool']);
  const state=fn(0x15955bc,'int',['pointer']);
  const cause=fn(0x15956b0,'int',['pointer']);
  const select=fn(0x159aed8,'bool',['pointer','pointer']);
  const disconnect=fn(0x1596de8,'void',['pointer']);
  const inRoom=fn(0x15955fc,'bool',['pointer']);
  const currentRoom=fn(0x1596474,'pointer',['pointer']);
  const playerCount=fn(0x159f410,'int',['pointer']);
  const htctor=fn(0x16e4a9c,'void',['pointer']);
  const vectorctor=fn(0x15961b4,'void',['pointer','pointer','uint','uint','uint']);
  const optionsctor=fn(0x15a62f8,'void',['pointer','bool','bool','uchar','pointer','pointer','pointer','uchar','int','int']);
  const create=fn(0x1598860,'bool',['pointer','pointer','pointer']);
  const join=fn(0x159779c,'bool',['pointer','pointer','int','int']);
  const objectctor=fn(0x16ed650,'void',['pointer','pointer','uchar','uchar','bool']);
  const eventOptionsCtor=fn(0x15a4e74,'void',['pointer','uchar','uchar','pointer','int16','uchar','uchar','bool','int']);
  const raise=fn(0x15a1838,'bool',['pointer','bool','pointer','uchar','pointer']);
  const objectType=fn(0x16ec190,'uchar',['pointer']);
  const dimensions=fn(0x16ec1dc,'uchar',['pointer']);
  const intValue=fn(0x1595f5c,'int',['pointer']);
  function alloc(n){const p=Memory.alloc(n);p.writeByteArray(new Uint8Array(n));keep.push(p);return p;}
  function string(s){const p=alloc(128);jctor(p,Memory.allocUtf8String(s));return p;}
  const clients=[];
  for(let index=0;index<2;index++){
  const client=alloc(4096),listener=alloc(64),vtable=alloc(64*8);
  // This SDK's Listener is a void callback interface. Supply inert listeners in
  // this synthetic process; the SDK alone changes connection state.
  for(let i=0;i<64;i++) {
    const cb=new NativeCallback((a,b,c,d,e,f,g,h)=>{
      if(i!==2)log('listener',{client:index,slot:i,code:b.toInt32()});
      if(i===9 && c.toInt32()===190){
        const valid=objectType(d)===105 && dimensions(d)===0 && intValue(d)===424242;
        clients[index].received=valid;log('custom-event',{client:index,sender:b.toInt32(),code:190,payloadVerified:valid});
      }
    },'void',Array(8).fill('pointer'));
    keep.push(cb);vtable.add(i*8).writePointer(cb);
  }
  listener.writePointer(vtable);
  ctor(client,listener,string('9b037705-051b-4962-bb0a-0b18097520db'),string('saomd-native-sdk-probe-v1'),0,0,0);
  const auth=alloc(512);authctor(auth);
  log('constructed',{client:index,state:state(client)});
  const accepted=connect(client,auth,string('SAOMD-synthetic-native-'+index),string('ns.photonengine.io:5058'),0);
  log('connect-request',{client:index,accepted});
  clients.push({pointer:client,last:-1,regionSelected:false,joined:false,sent:false,received:false});
  }
  const roomName=string('saomd-native-'+Date.now());
  const table=alloc(256);htctor(table);
  const vector=alloc(256);vectorctor(vector,ptr(0),0,0,10);
  const options=alloc(512);optionsctor(options,0,1,2,table,vector,string(''),0,0,0);
  const value=alloc(4);value.writeS32(424242);
  const payload=alloc(128);objectctor(payload,value,105,0,1);
  const eventOptions=alloc(256);eventOptionsCtor(eventOptions,0,0,ptr(0),0,0,0,0,0);
  let ticks=0,created=false,joining=false,passed=false;
  const timer=setInterval(()=>{
    try {
      for(let index=0;index<clients.length;index++){
      const row=clients[index],client=row.pointer;
      service(client,1);
      const s=state(client);
      if(s!==row.last){log('state',{client:index,value:s,cause:cause(client)});row.last=s;}
      // selectRegion is rejected until the real NameServer region result exists.
      if(!row.regionSelected && ticks%50===0){row.regionSelected=select(client,string('asia'));if(row.regionSelected)log('region-selected',{client:index});}
      if(index===0 && s===9 && !created){created=!!create(client,roomName,options);log('create-request',{accepted:created});}
      if(index===1 && s===9 && !joining && inRoom(clients[0].pointer)){joining=!!join(client,roomName,0,0);log('join-request',{accepted:joining});}
      row.joined=!!inRoom(client);
      }
      if(clients.every(row=>row.joined && playerCount(currentRoom(row.pointer))===2)){
        for(let index=0;index<clients.length;index++){
          const row=clients[index];
          if(!row.sent){row.sent=!!raise(row.pointer.add(8),1,payload,190,eventOptions);log('raise-event',{client:index,accepted:row.sent});}
        }
      }
      if(!passed && clients.every(row=>row.received)){
        passed=true;log('PASS-native-room-events',{clients:2,playerCounts:clients.map(row=>playerCount(currentRoom(row.pointer)))});
      }
      if(++ticks>=2250 || passed){
        clearInterval(timer);for(const row of clients)disconnect(row.pointer);
        let cleanupTicks=0;
        const cleanup=setInterval(()=>{
          for(const row of clients)service(row.pointer,1);
          if(++cleanupTicks===100){clearInterval(cleanup);log('finished',{roomPassed:passed,states:clients.map(row=>state(row.pointer))});}
        },20);
      }
    }catch(error){clearInterval(timer);log('error',{message:String(error)});}
  },20);
}
setTimeout(()=>{try{run();}catch(error){log('error',{message:String(error),stack:error.stack});}},1000);
