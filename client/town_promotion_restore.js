/* Original build555 Town BannerWidget, fed only by authenticated active Scout metadata.
 * No payment, wallet, roster, multiplayer, renderer or global feature-gate changes. */
'use strict';
const TOWN_PROMO_ROOT='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/';
function selectTownPromotions(envelope){
  if(!envelope || envelope.scope!=='r5-in-game-scout-preview' ||
     !envelope.catalog || envelope.catalog.scope!=='registered-live-scout-catalog' ||
     envelope.catalog.build!==555 || !Array.isArray(envelope.catalog.banners) ||
     envelope.catalog.banners.length>64)throw Error('Invalid authenticated Town promotion catalog');
  const seen=new Set(),out=[];
  for(const entry of envelope.catalog.banners){
    const p=entry && entry.townPromo;
    if(!p || p.actionKind!=='scout' || !Number.isSafeInteger(p.masterBannerId) ||
       p.masterBannerId<1 || p.masterBannerId>0x7fffffff ||
       !Number.isSafeInteger(p.sourceTargetId) || p.sourceTargetId<1 || p.sourceTargetId>0x7fffffff ||
       !Number.isSafeInteger(p.manifestRevision) || p.manifestRevision<1 ||
       typeof p.cachePath!=='string' || !/^banner-preview\/[A-Za-z0-9_-][A-Za-z0-9_.-]*\.png$/.test(p.cachePath) ||
       p.cachePath.includes('..') || seen.has(p.masterBannerId))continue;
    seen.add(p.masterBannerId);out.push({id:p.masterBannerId,source:p.sourceTargetId,
      revision:p.manifestRevision,path:TOWN_PROMO_ROOT+p.cachePath});
    if(out.length===16)break;
  }
  return out;
}
function readTownPromotionCache(env=globalThis){
  // The renderer never calls Java or starts a worker through JNI. The existing
  // Java login worker atomically publishes only bounded public promotion data.
  let file;
  try{
    file=new env.File(TOWN_PROMO_ROOT+'town-promotions/catalog.json','r');
    const raw=file.readText(524289);if(raw.length<20 || raw.length>524288)return null;
    const value=JSON.parse(raw),now=Date.now();
    if(value.preparedForProcess!==env.Process.id || !Number.isSafeInteger(value.preparedAt) ||
       !Number.isSafeInteger(value.validUntil) || value.preparedAt>now || value.validUntil<=now ||
       value.validUntil-value.preparedAt!==300000)return null;
    return value;
  }catch(_){return null;}finally{if(file)file.close();}
}
function installTownPromotionRestore(game,env=globalThis,report=()=>{},readCache=()=>readTownPromotionCache(env),options={}){
  if(game.name!=='libcocos2dcpp.so' || game.size!==40330504)throw Error('Unverified Town promotion native image');
  const pins=[[0xfd4d74,0x6db923e9],[0xc319b0,0xa9be4ff4],
    [0xba2194,0xa9bd57f6],[0x152d564,0xa9be4ff4],[0x17dfc90,0xa9bc5ff8]];
  for(const [rva,word] of pins)if(game.base.add(rva).readU32()!==word)throw Error('Town promotion native prefix mismatch');
  const nf=(rva,r,a)=>new env.NativeFunction(game.base.add(rva),r,a),M=env.Memory;
  const lookup=nf(0xc319b0,'pointer',['pointer','uint']),manager=nf(0xba2194,'pointer',[]);
  const getFiles=nf(0x152d564,'pointer',[]),addSearch=nf(0x17dfc90,'void',['pointer','pointer','uchar']);
  const retained=[],hooks=[];let searchAdded=false,busy=false,logCount=0;
  const log=(name,data={})=>{if(logCount++<100)report(name,data);};
  function withString(text,callback){
    const value=M.alloc(24),bytes=M.allocUtf8String(text);value.writeByteArray(new Uint8Array(24));
    value.writeU64((Math.ceil((text.length+1)/16)*16)|1);value.add(8).writeU64(text.length);value.add(16).writePointer(bytes);
    return callback(value);
  }
  function exists(path){
    const files=getFiles();if(files.isNull())return false;
    const check=new env.NativeFunction(files.readPointer().add(0xe8).readPointer(),'bool',['pointer','pointer']);
    return withString(path,s=>!!check(files,s));
  }
  hooks.push(env.Interceptor.attach(game.base.add(0xfd4d74),{
    onEnter(args){
      if(args[2].toInt32()!==1 || busy)return;
      busy=true;this.town=true;this.thread=this.threadId;
      let stage=0;
      try{
        const begin=args[1].readPointer(),end=args[1].add(8).readPointer();
        if(!begin.equals(end)){log('town-promo-existing-list-preserved');return;}
        const cached=readCache();if(!cached){log('town-promo-cache-not-ready');return;}
        stage=1;
        const master=manager();if(master.isNull())return;
        if(!searchAdded){
          const files=getFiles();if(files.isNull())return;
          stage=2;
          withString(TOWN_PROMO_ROOT+'town-promotions/',s=>addSearch(files,s,1));searchAdded=true;
        }
        stage=3;
        const originals={10:[20023,'images/lottery/002/20021_scout_banner.png'],15:[20033,'images/lottery/003/20033_scout_banner.png'],
          2171195:[171195,'images/lottery/119/171191_scout_banner.png'],220371:[20371,'images/lottery/037/20371_scout_banner.png'],
          220591:[20591,'images/lottery/059/20591_scout_banner.png']};
        const ready=selectTownPromotions(cached).filter(p=>originals[p.id] && originals[p.id][0]===p.source &&
          !lookup(master,p.id).isNull() && exists(originals[p.id][1]));
        if(!ready.length){log('town-promo-no-verified-assets');return;}
        if(retained.length>=128){log('town-promo-retention-limit');return;}
        const array=M.alloc(ready.length*8),objects=[];
        for(let i=0;i<ready.length;i++){
          const p=ready[i],object=M.alloc(0x80);object.writeByteArray(new Uint8Array(0x80));object.writeU32(p.id);
          array.add(i*8).writePointer(object);objects.push(object);
        }
        const vector=M.alloc(24);vector.writePointer(array);vector.add(8).writePointer(array.add(ready.length*8));vector.add(16).writePointer(array.add(ready.length*8));
        retained.push({vector,array,objects});args[1]=vector;
        log('town-promo-original-list-supplied',{count:ready.length});
      }catch(error){log('town-promo-list-unavailable',{stage,error:String(error).slice(0,120)});}
    },onLeave(){if(this.town)busy=false;}
  }));
  if(options.traceShop===true){
    const entries=[[0xfdaf18,'shop-native-button'],[0xcfcbb4,'shop-native-layer'],[0x122f89c,'shop-native-ui']];
    for(const [rva] of entries)if(game.base.add(rva).readU32()!==0xa9be4ff4)throw Error('Shop observation prefix mismatch');
    for(const [rva,name] of entries)hooks.push(env.Interceptor.attach(game.base.add(rva),{
      onEnter(){log(name+'-enter');},onLeave(){log(name+'-leave');}
    }));
  }
  if(options.restoreDiamondShop===true)hooks.push(...installDiamondShopEntry(game,env,report));
  log('town-promotion-adapter-ready');return {hooks};
}
// Restore only the original type-0 diamond Shop entry. Other offline checks,
// party restrictions, billing callbacks and balances retain their own behavior.
function installDiamondShopEntry(game,env,report=()=>{}){
  if(game.name!=='libcocos2dcpp.so'||game.size!==40330504)throw Error('Unverified Shop native image');
  for(const [rva,word] of [[0xb23904,0x94020196],[0xb2390c,0x370003e8],[0xb23918,0xb9402508]])
    if(game.base.add(rva).readU32()!==word)throw Error('Shop entry prefix mismatch');
  const scopes=new Map();let count=0;
  return [env.Interceptor.attach(game.base.add(0xb238dc),{
    onEnter(args){
      let diamond=false;
      try{const data=args[1].add(0x20).readPointer();diamond=!data.isNull()&&data.add(0x24).readU32()===0;}catch(_){}
      const stack=scopes.get(this.threadId)||[];stack.push(diamond);scopes.set(this.threadId,stack);
    },onLeave(){const stack=scopes.get(this.threadId);if(stack){stack.pop();if(!stack.length)scopes.delete(this.threadId);}}
  }),env.Interceptor.attach(game.base.add(0xba3f5c),{
    onEnter(){const stack=scopes.get(this.threadId);this.diamond=!!stack&&stack[stack.length-1]===true&&this.returnAddress.equals(game.base.add(0xb23908));},
    onLeave(result){if(this.diamond&&result.toInt32()===1){result.replace(0);if(count++<20)report('diamond-shop-original-entry-restored');}}
  })];
}
if(typeof module!=='undefined')module.exports={selectTownPromotions,readTownPromotionCache,installTownPromotionRestore,installDiamondShopEntry};
else globalThis.installTownPromotionRestore=installTownPromotionRestore;

