/* Private reconstruction: original tutorial UI + authenticated one-time delivery.
 * Credentials stay in Java. Both asynchronous responses run on Cocos GL.
 */
;(function(){
 'use strict';
 let context=null,callback=null,configured=false,pending=null,lastDelivery=null,listGeneration=0;
 let ownedPlan=null,ownerApi=null,repairingOwners=false;
 const gameModule=Process.getModuleByName('libcocos2dcpp.so'),bridgeModule=Process.getModuleByName('libsaomd_party_tick.so');
 const game=()=>gameModule.base,bridge=()=>bridgeModule;
 const mode=new NativeFunction(bridge().getExportByName('sl_tutorial_mode'),'uint',['pointer']);
 const sendRequest=new NativeFunction(bridge().getExportByName('sl_request_tutorial'),'int',['uint']);
 const rootPath=new NativeFunction(bridge().getExportByName('sl_tutorial_resource_root'),'pointer',[]);
 function eligible(){return mode(ptr(0))===0;}
 const logger=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
 const logTag=Memory.allocUtf8String('SAOMD_TUTORIAL_SCOUT');
 function log(event){try{logger(4,logTag,Memory.allocUtf8String(event));}catch(_){}}
 function setup(){
  if(configured)return;
  callback=new NativeCallback((operation,payload)=>{
   const target=pending;pending=null;
   try{
    if(!target||!eligible())throw Error('Tutorial context unavailable');
    const value=JSON.parse(payload.readUtf8String());
    if(value.version!==1||value.build!==555||value.scope!=='reconstructed-free-tutorial-scout'||value.cost!==0||value.revision!=='approximate-seven-v1'||typeof value.player_id!=='string')throw Error('Tutorial response unavailable');
    if(operation===1){
     if(!value.eligible||value.banner?.info?.id!==4005||value.banner.info.type!==4)throw Error('Tutorial list unavailable');
     const root=rootPath();
     if(root.isNull())throw Error('Tutorial resource root unavailable');
     const path=root.readUtf8String()+'/images/lottery/image_lottery_tutorial_4005_s.png';
     value.banner.info.preview_image_path=path;
     globalThis.SAOMDTutorialScoutEnabled=true;
     if(target.images)target.images.setDynamic(4005,path);
     target.adapter.deliverList(target.api,4,[value.banner]);
     context={...target,generation:++listGeneration};log('tutorial-scout-free-list-delivered');
    }else if(operation===2){
     // A new original guide/listener must receive the saved receipt too.
     // Suppress duplicates only within this catalogue instance, not forever
     // for the process. The server still grants the character exactly once.
     const deliveryKey=value.claim_id+':'+target.generation;
     if(deliveryKey===lastDelivery)return;
     if(![35001,65001,25001,25002,85001,145001,105003].includes(value.master_id)||!value.owned_profile||value.owned_profile.player?.id!==value.player_id)throw Error('Tutorial ownership unavailable');
     const inventory=value.owned_profile.inventory;
     if(!Array.isArray(inventory)||inventory.length!==2||!inventory.some(r=>r.character_id===11001)||!inventory.some(r=>r.character_id===value.master_id&&r.rarity===5))throw Error('Tutorial owner set invalid');
     const sorted=inventory.filter(r=>r.character_id!==11001).sort((a,b)=>a.backend_owned_id-b.backend_owned_id);
     const rows=inventory.map(r=>({masterId:r.character_id,localId:r.character_id===11001?1:sorted.indexOf(r)+2,backendOwnedId:r.backend_owned_id,expectedBackendLevel:r.level}));
     const plan={scope:'r5-original-native-scout-delivery-plan',requestKey:value.claim_id,drawId:value.claim_id,expectedNativeCount:2,expectedNativeRows:rows,newMasterIds:[value.master_id]};
     const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
     if(!hydrator||hydrator.prepareScoutResultOwner(target.api,plan)!==true)throw Error('Tutorial native owner pending');
     // Keep the authenticated plan for the subsequent ORIGINAL party reader.
     // A later dummy response may repopulate the same native roster header.
     ownedPlan=plan;ownerApi=target.api;
     const codec=SAOMDNativeCodec.create(game()),resultAdapter=SAOMDNativeScoutResult.create(game(),codec);
     const item={master_data_id:value.master_id,user_data_id:2,id:2,master_character_id:value.master_id,level:1,character_replace_item_id:0,item_type:1,amount:1,total:1,animation_rarity:5,replace_item_amount:0,is_new:true,is_evolution:false};
     const owner=resultAdapter.parse([item]),result=Memory.alloc(0x80);result.writeByteArray(new Array(0x80).fill(0));
     for(const n of [0,8,16])result.add(n).writePointer(owner.vector.add(n).readPointer());
     result.add(0x20).writeS32(value.diamonds);result.add(0x28).writeU32(4005);result.add(0x2c).writeS32(1);
     const eventName='GameApiEvent::drawLotteryEventName',text=Memory.allocUtf8String(eventName),name=Memory.alloc(24);
     name.writeU64((Math.ceil((eventName.length+1)/16)*16)|1);name.add(8).writeU64(eventName.length);name.add(16).writePointer(text);
     const message=Memory.alloc(24);message.writeByteArray(new Array(24).fill(0));
     const deliver=new NativeFunction(game().add(0xdd8f04),'void',['pointer','pointer','pointer','int','int','pointer','int']);
     lastDelivery=deliveryKey;log('tutorial-scout-native-result-enter');
     deliver(ptr(0),name,result,1,0,message,0);
     log('tutorial-scout-native-result-return');
     // Original scenes retain these records asynchronously. Keep until process exit.
     retained.push({owner,result,name,text,message});
    }
   }catch(error){log('tutorial-scout-response-or-native-delivery-pending');
    const known=['Invalid dynamic Scout banner image','Tutorial response unavailable','Tutorial context unavailable','Tutorial list unavailable','Tutorial resource root unavailable','Tutorial native owner pending','expected DummyDriver'];
    if(known.includes(String(error.message)))log('tutorial-scout-failure-'+String(error.message));
   }
  },'void',['uint','pointer']);
  const configure=new NativeFunction(bridge().getExportByName('sl_configure_tutorial_response'),'int',['pointer']);
  if(configure(callback)!==1)throw Error('Tutorial response binding unavailable');configured=true;
 }
 const retained=[];
 function request(operation,target){setup();if(pending)return true;pending=target;
  log('tutorial-scout-request-dispatch-'+operation);
  const accepted=sendRequest(operation)===1;
  if(!accepted){pending=null;log('tutorial-scout-request-not-ready');}return accepted;
 }
 globalThis.SAOMDTutorialScout={
  ensureOwners(api){
   if(!eligible()||!ownedPlan||!ownerApi||!api||api.isNull()||!api.equals(ownerApi)||repairingOwners)return false;
   repairingOwners=true;
   try{
    const hydrator=globalThis.SAOMDR5OwnedNativeHydrator;
    const ready=!!hydrator&&hydrator.prepareScoutResultOwner(api,ownedPlan)===true;
    log(ready?'tutorial-party-native-owners-revalidated':'tutorial-party-native-owners-pending');
    // Bounded structural diagnostic only; no account ID or token is logged.
    log(api.add(0x80).readU64().toString()==='1'?'tutorial-party-session-is-dummy-owner':'tutorial-party-session-is-mapped-owner');
    return ready;
   }catch(_){log('tutorial-party-native-owners-pending');return false;}
   finally{repairingOwners=false;}
  },
  list(api,adapter,images){log('tutorial-scout-list-enter');if(!eligible())return false;log('tutorial-scout-list-eligible');request(1,{api,adapter,images});return true;},
  draw(api,id,countType,route,step,other){
   if(!eligible())return false;
   if(!context||id!==4005||countType!==1||route!==4||step!==0||other!==0){log('tutorial-scout-invalid-confirm');return true;}
   request(2,{...context,api});return true;
  }
 };
 try{setup();log('tutorial-scout-response-bridge-configured-at-boot');}catch(_){log('tutorial-scout-response-bridge-unavailable-at-boot');}
})();
