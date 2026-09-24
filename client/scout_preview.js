/* Experimental local banner preview. Draws and detail requests stay disabled. */
'use strict';
globalThis.SAOMDScoutPreview = (() => {
  const retained = [];
  function install(base) {
    const codec = SAOMDNativeCodec.create(base);
    const adapter = SAOMDNativeLottery.create(base, codec);
    const banner = {
      info: {id: 555001, type: 2, name: 'Personal Scout preview',
        description: 'Connection preview only. Draws are not enabled yet.',
        button_image_path: '', opened_at: 0, closed_at: 2147483647,
        step: 0, step_type: [], label_image: []},
      item: [], price_list: [
        {consume_type: 1, consume_master_item_id: 0, remain_limit_count: 0,
          count_type: 1, price: 25, bonus_item_id: 0},
        {consume_type: 1, consume_master_item_id: 0, remain_limit_count: 0,
          count_type: 2, price: 275, bonus_item_id: 0}
      ]
    };
    const listeners = [], replacements = [], setters = new Set();
    function replace(offset, callback) {
      retained.push(callback);
      Interceptor.replace(base.add(offset), callback);
      replacements.push(base.add(offset));
    }
    function dispose() {
      listeners.splice(0).forEach(listener => listener.detach());
      replacements.splice(0).forEach(address => Interceptor.revert(address));
    }
    try {
      replace(0xdecce0, new NativeCallback((api, requestType) => {
        try {
          const count = adapter.deliverList(api, requestType, [banner]);
          send({event: 'scout-preview-list-delivered', count, requestType});
        } catch (error) {
          send({event: 'scout-preview-list-failed', reason: String(error.message)});
        }
      }, 'void', ['pointer', 'int']));
      // No backend draw can be triggered from this preview.
      replace(0xded2d8, new NativeCallback(() => {
        send({event: 'scout-preview-draw-disabled'});
      }, 'void', ['pointer', 'uint', 'int', 'int', 'uint', 'uint', 'pointer']));
      replace(0xdecf04, new NativeCallback(() => {
        send({event: 'scout-preview-detail-disabled'});
      }, 'void', ['pointer', 'uint', 'int']));
      listeners.push(Interceptor.attach(base.add(0xfb0a40), {
        onEnter() { this.caller = this.returnAddress.sub(base).toString(); },
        onLeave(result) {
          try {
            let slot, callReturn, enabled;
            if (this.caller === '0x11746a4') {
              slot = 0x160; callReturn = base.add(0x11746d4); enabled = 0;
            } else if (this.caller === '0x11746fc') {
              slot = 0x560; callReturn = base.add(0x117474c); enabled = 1;
            } else return;
            if (result.isNull()) return;
            const method = result.readPointer().add(slot).readPointer();
            const key = method.toString() + ':' + callReturn.toString();
            if (setters.has(key)) return;
            if (method.compare(base.add(0x987c10)) < 0 || method.compare(base.add(0x1b48460)) >= 0)
              throw Error('unexpected UI setter address');
            listeners.push(Interceptor.attach(method, {
              onEnter(args) {
                if (!this.returnAddress.equals(callReturn)) return;
                args[1] = ptr(enabled);
                send({event: 'scout-preview-footer-update', component: enabled ? 'button' : 'padlock'});
              }
            }));
            setters.add(key);
          } catch (error) { send({event:'scout-preview-footer-failed', reason:String(error.message)}); }
        }
      }));
      send({event: 'scout-preview-ready', source: 'local-fixture', drawsEnabled: false});
      return {dispose};
    } catch (error) { dispose(); throw error; }
  }
  return Object.freeze({install});
})();
