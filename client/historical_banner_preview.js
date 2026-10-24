/* Original scout_top PNGs; prices are nonfunctional preview placeholders. */
globalThis.SAOMDHistoricalBanners = [
  {
    "info": {
      "id": 556001,
      "type": 2,
      "name": "Start Dash Scout [Artwork preview]",
      "description": "Original extracted in-game artwork. Draws disabled; full pools, rates and rules remain unverified.",
      "button_image_path": "",
      "opened_at": 0,
      "closed_at": 2147483647,
      "step": 0,
      "step_type": [],
      "label_image": [],
      "preview_image_path": "/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview/20013_scout_top.png"
    },
    "item": [],
    "price_list": [
      {
        "consume_type": 1,
        "consume_master_item_id": 0,
        "remain_limit_count": 0,
        "count_type": 1,
        "price": 25,
        "bonus_item_id": 0
      }
    ]
  },
  {
    "info": {
      "id": 556091,
      "type": 2,
      "name": "Through the Sunlight \u2014 Comeback [Artwork preview]",
      "description": "Original extracted in-game artwork. Draws disabled; full pools, rates and rules remain unverified.",
      "button_image_path": "",
      "opened_at": 0,
      "closed_at": 2147483647,
      "step": 0,
      "step_type": [],
      "label_image": [],
      "preview_image_path": "/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview/21091_scout_top_s.png"
    },
    "item": [],
    "price_list": [
      {
        "consume_type": 1,
        "consume_master_item_id": 0,
        "remain_limit_count": 0,
        "count_type": 1,
        "price": 25,
        "bonus_item_id": 0
      }
    ]
  },
  {
    "info": {
      "id": 556109,
      "type": 2,
      "name": "Catnap on a Starry Night \u2014 Return [Artwork preview]",
      "description": "Original extracted in-game artwork. Draws disabled; full pools, rates and rules remain unverified.",
      "button_image_path": "",
      "opened_at": 0,
      "closed_at": 2147483647,
      "step": 0,
      "step_type": [],
      "label_image": [],
      "preview_image_path": "/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview/21511_scout_top_s.png"
    },
    "item": [],
    "price_list": [
      {
        "consume_type": 1,
        "consume_master_item_id": 0,
        "remain_limit_count": 0,
        "count_type": 1,
        "price": 25,
        "bonus_item_id": 0
      }
    ]
  }
];
globalThis.SAOMDHistoricalBannerImages = (() => {
  function diag(payload) {
    try { send(payload); } catch (_) {}
    try {
      if (globalThis.SAOMDM8ScoutEvent && payload && typeof payload.event === 'string')
        globalThis.SAOMDM8ScoutEvent(payload.event);
    } catch (_) {}
  }
  function install(base) {
    const paths = new Map(SAOMDHistoricalBanners.map(e => [e.info.id, e.info.preview_image_path]));
    if (globalThis.SAOMDDreamStageImage) paths.set(555001, globalThis.SAOMDDreamStageImage);
    const assign = new NativeFunction(base.add(0xb0dcfc), 'pointer', ['pointer','pointer']);
    function withString(text, callback) {
      const bytes=Memory.allocUtf8String(text), value=Memory.alloc(24);
      value.writeByteArray(new Array(24).fill(0));
      value.writeU64((Math.ceil((text.length+1)/16)*16)|1);
      value.add(8).writeU64(text.length);value.add(16).writePointer(bytes);
      return callback(value);
    }
    // fbc710 returns a C++ string via x8. Only intercept the two Scout UI callers.
    const hook=Interceptor.attach(base.add(0xfbc710), {
      onEnter(args) {
        const caller=this.returnAddress.sub(base).toInt32(), id=args[0].toUInt32();
        this.path=[0x115d994,0x115e0c0].includes(caller) ? paths.get(id) : null;
        this.output=this.path ? this.context.x8 : null;this.bannerId=id;
      },
      onLeave() {
        if(!this.path)return;
        try {
          const files=new NativeFunction(base.add(0x152d564),'pointer',[])();
          const exists=new NativeFunction(files.readPointer().add(0xe8).readPointer(),'bool',['pointer','pointer']);
          withString(this.path, value => {
            const available=Boolean(exists(files,value));
            diag({event:'scout-preview-banner-file',bannerId:this.bannerId,available});
            if(!available)throw Error('Archived picture is not accessible to the app; run Install-BannerPreview.ps1');
            // Copy into native-owned storage; the caller later destroys the returned string.
            assign(this.output,value);
            diag({event:'scout-preview-banner-image-routed',bannerId:this.bannerId});
          });
        } catch(error){diag({event:'scout-preview-banner-image-failed',bannerId:this.bannerId,reason:String(error.message)});}
      }
    });
    return {
      setDynamic(clientId,path){
        if(!Number.isSafeInteger(clientId)||clientId<=0||
           typeof path!=='string'||(!path.startsWith('/sdcard/Android/data/com.bandainamcoent.saomdeu/files/') && !(globalThis.SAOMDTutorialScoutEnabled === true && clientId === 4005 && /^\/data\/user\/[0-9]+\/com\.bandainamcoent\.saomdeu\/files\/download\/images\/lottery\/image_lottery_tutorial_4005_s\.png$/.test(path))))
          throw Error('Invalid dynamic Scout banner image');
        paths.set(clientId,path);
      },
      dispose(){hook.detach();}
    };
  }
  return Object.freeze({install});
})();
