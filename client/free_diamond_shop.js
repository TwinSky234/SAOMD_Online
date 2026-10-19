/* Original diamond Shop rows, private free catalog and file-only Java handoff.
 * No Java/JNI calls on the rendering thread; no Google Play receipt simulation. */
'use strict';
function installFreeDiamondShop(game,env=globalThis,report=()=>{}){
 if(game.name!=='libcocos2dcpp.so'||game.size!==40330504)throw Error('Unverified free Shop image');
 const base=game.base,M=env.Memory,ROOT='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/free-shop/';
 const nf=(a,r,t)=>new env.NativeFunction(base.add(a),r,t);
 for(const [a,w] of [[0x122edb8,0xd503201f],[0xdf57cc,0xa9be4ff4],[0x122e61c,0xa9ba6ffc],[0x12313f8,0xa9bd57f6],[0xde0810,0xb9062001]])
  if(base.add(a).readU32()!==w)throw Error('Free Shop native prefix mismatch '+a.toString(16));
 const assign=nf(0xe182f4,'void',['pointer','pointer','pointer']);
 const rows=nf(0x122fcf0,'void',['pointer']),hidePending=nf(0xd0de44,'void',[]);
 const destroy=nf(0xcca758,'void',['pointer']),getApi=nf(0xdce210,'pointer',[]);
 const setBalance=nf(0xde0810,'void',['pointer','int']);
 const originalRequest=nf(0xdf57cc,'void',['pointer']);
 const setters=[[0xccc2ec,'id'],[0xccc3bc,'name'],[0xccc4a0,'price_label'],[0xccc574,'image']]
  .map(([a,key])=>[nf(a,'void',['pointer','pointer']),key]);
 const amounts=[5,25,50,125,250,360,700],retained=[],hooks=[];let ui=null,rendered=null,logCount=0,searchAdded=false;
 const log=(e,d={})=>{if(logCount++<80)report(e,d);};
 function read(name){let file;try{
  file=new env.File(ROOT+name,'r');const text=file.readText(32769);if(text.length>32768)return null;
  const v=JSON.parse(text),now=Date.now();if(v.preparedForProcess!==env.Process.id||!Number.isSafeInteger(v.preparedAt)||!Number.isSafeInteger(v.validUntil)||
   v.preparedAt>now||v.validUntil<now||v.validUntil-v.preparedAt!==300000)return null;return v;
 }catch(_){return null;}finally{if(file)file.close();}}
 function catalog(){const v=read('catalog.json');if(!v||v.scope!=='registered-free-diamond-shop'||v.build!==555||!Array.isArray(v.products)||v.products.length!==7)return null;
  if(typeof v.player_id!=='string'||!/^[-0-9a-f]{36}$/i.test(v.player_id))return null;
  for(let i=0;i<7;i++){const p=v.products[i],n=amounts[i];if(p.id!=='md-'+n||p.diamonds!==n||p.cost!==0||p.price_label!=='FREE')return null;}
  return v;
 }
 function withString(text,fn){const s=M.alloc(24);s.writeByteArray(new Uint8Array(24));
  if(text.length<=22){s.writeU8(text.length*2);s.add(1).writeUtf8String(text);fn(s);}
  else{const bytes=M.allocUtf8String(text);s.writeU64(Math.ceil((text.length+1)/16)*16+1);s.add(8).writeU64(text.length);s.add(16).writePointer(bytes);fn(s);}
 }
 function validUi(){return ui&&!ui.isNull()&&ui.readPointer().equals(base.add(0x23a9b00));}
 function fill(){
  if(!validUi())return false;if(rendered&&rendered.equals(ui))return true;
  const v=catalog();if(!v){log('free-shop-catalog-not-ready');return false;}
  const files=nf(0x152d564,'pointer',[])();
  if(!searchAdded){withString('/sdcard/Android/data/com.bandainamcoent.saomdeu/files/town-promotions/',s=>nf(0x17dfc90,'void',['pointer','pointer','uchar'])(files,s,1));searchAdded=true;}
  const field=ui.add(0x870);if(!field.readPointer().equals(field.add(8).readPointer())){log('free-shop-existing-rows-preserved');return false;}
  const data=M.alloc(7*0x1a8);data.writeByteArray(new Uint8Array(7*0x1a8));let constructed=0;
  try{
   for(let i=0;i<7;i++){const p=data.add(i*0x1a8),entry={id:v.products[i].id,name:'Memory Diamonds x'+amounts[i],price_label:'FREE',image:'free.png'};
    constructed++;for(const [setter,key]of setters)withString(entry[key],s=>setter(p,s));}
   // Original vector assignment deep-copies all non-trivial Product fields.
   assign(field,data,data.add(7*0x1a8));rows(ui);rendered=ui;log('free-shop-original-rows-ready',{count:7});return true;
  }finally{for(let i=0;i<constructed;i++)destroy(data.add(i*0x1a8));}
 }
 function applyWallet(){try{
  const v=read('wallet.json'),c=catalog();if(!v||!c||v.scope!=='verified-free-shop-wallet'||v.player_id!==c.player_id||
   !Number.isSafeInteger(v.diamonds)||v.diamonds<0||v.diamonds>2147483647)return;
  const api=getApi();if(api.isNull())return;const driver=api.add(0x10).readPointer();
  if(driver.isNull()||!driver.readPointer().equals(base.add(0x2203158)))return;
  setBalance(api,v.diamonds);log('free-shop-confirmed-wallet-applied');
 }catch(_){log('free-shop-wallet-unavailable');}}
 hooks.push(env.Interceptor.attach(base.add(0x122e61c),{onEnter(args){this.shop=args[0];},onLeave(result){if(result.toInt32()===1){ui=this.shop;rendered=null;try{fill();applyWallet();}catch(error){log('free-shop-render-failed',{reason:String(error.message).slice(0,90)});}finally{hidePending();}}}}));
 const query=new env.NativeCallback(function(api){if(!validUi()){originalRequest(api);return;}
  try{fill();applyWallet();}catch(error){log('free-shop-render-failed',{reason:String(error.message).slice(0,90)});}finally{hidePending();}
 },'void',['pointer']);retained.push(query);env.Interceptor.replace(base.add(0xdf57cc),query);
 const buy=new env.NativeCallback(function(owner,button,phase,product){
  if(phase!==2||!validUi()||!owner.equals(ui))return;
  try{
   const begin=ui.add(0x870).readPointer(),end=ui.add(0x878).readPointer(),delta=product.sub(begin).toInt32();
   if(delta<0||delta%0x1a8||delta>=7*0x1a8||!end.equals(begin.add(7*0x1a8)))throw Error('Unknown Shop row');
   const index=delta/0x1a8;if(!catalog())throw Error('Catalog expired');applyWallet();
   let file;try{file=new env.File(ROOT+'request.json','w');file.write(JSON.stringify({preparedForProcess:env.Process.id,nonce:Date.now(),product_id:'md-'+amounts[index]}));file.flush();}finally{if(file)file.close();}
   log('free-shop-claim-confirmation-requested');
  }catch(error){log('free-shop-claim-not-submitted',{reason:String(error.message).slice(0,90)});}
 },'void',['pointer','pointer','int','pointer']);retained.push(buy);env.Interceptor.replace(base.add(0x12313f8),buy);
 log('free-shop-adapter-ready');return {hooks,retained,onShopExit(owner){if(ui&&owner.equals(ui)){applyWallet();ui=null;rendered=null;}}};
}
if(typeof module!=='undefined')module.exports={installFreeDiamondShop};else globalThis.installFreeDiamondShop=installFreeDiamondShop;


