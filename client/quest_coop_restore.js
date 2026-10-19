/* Build555 quest-party entry diagnostics. No account, inventory or room writes. */
'use strict';
function installQuestCoopDiagnostics(game,env=globalThis,report=()=>{}){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504||env.Process.arch!=='arm64')throw Error('Unverified quest client');
 const sites={search:[0xde7060,0xa9bc5ff8],joinNumber:[0xde74e4,0xa9bd57f6],
  joinRoom:[0xde7794,0xa9bd57f6],searchResult:[0xe2f488,0xa9bb67fa],
  joinResult:[0xe2ef58,0xa9bb67fa],nativeJoin:[0xc99860,0xa9bd57f6]};
 for(const [rva,prefix]of Object.values(sites))if(game.base.add(rva).readU32()!==prefix)throw Error('Quest handler guard failed at '+rva.toString(16));
 const hooks=[];let count=0;
 const log=(event,data={})=>{if(count++<160)report(event,data);};
 function partyNumber(p){
  try{const b=new Uint8Array(p.readByteArray(24));if(b[0]!==10||b[6]!==0)return null;
   const s=String.fromCharCode(...b.slice(1,6));return /^[0-9]{5}$/.test(s)?s:null;}catch(_){return null;}
 }
 for(const [name,[rva]]of Object.entries(sites))hooks.push(env.Interceptor.attach(game.base.add(rva),{
  onEnter(args){
   const out={};
   try{
    if(name==='search'){out.searchType=args[1].toInt32();out.questKey=args[2].toInt32();out.eventId=args[3].toInt32();
     const driver=args[0].add(16).readPointer();out.driverVtable=driver.readPointer().sub(game.base).toString();}
    if(name==='joinNumber')out.number=args[1].toInt32();
    if(name==='joinRoom')out.number=partyNumber(args[1]);
    if(name==='nativeJoin'){out.number=partyNumber(args[0].add(0x2a0));out.questId=args[0].add(0x334).readU32();out.mode=args[0].add(0x322).readU8();}
    if(name==='searchResult')out.success=args[2].readU8();
    if(name==='joinResult'){out.success=args[5].readU8();out.questId=args[3].readU32();out.difficulty=args[4].readU8();}
   }catch(_){out.unreadable=true;}
   log('quest-'+name+'-enter',out);
  },onLeave(){log('quest-'+name+'-leave');}
 }));
 log('quest-entry-diagnostics-ready');return {hooks};
}
if(typeof module!=='undefined')module.exports={installQuestCoopDiagnostics};
