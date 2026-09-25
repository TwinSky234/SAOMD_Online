/* Build-555 local fixture artwork repair; never changes saved illustration choices. */
'use strict';
globalThis.SAOMDScoutArtFix = (() => {
  const storyPaths = ['accident', 'field', 'first_battle', 'kirito_rage_spike',
    'logout_disabled', 'nervegear', 'no_logout'].map(name =>
      'images/quest/chapter/still/1001/still_01_' + name + '.jpg');
  function install(base) {
    let active = false, variantAvailable = false, stills = [], variants = new Set();
    const hooks = [];
    const copyAppend = new NativeFunction(base.add(0xc39804), 'void', ['pointer', 'pointer']);
    function withString(text, callback) {
      const bytes = Memory.allocUtf8String(text), value = Memory.alloc(24);
      value.writeByteArray(new Array(24).fill(0));
      value.writeU64((Math.ceil((text.length + 1) / 16) * 16) | 1);
      value.add(8).writeU64(text.length); value.add(16).writePointer(bytes);
      return callback(value);
    }
    try {
      hooks.push(Interceptor.attach(base.add(0xfbacf4), {
        onEnter(args) {
          if (!active || !variantAvailable || !variants.has(args[0].toUInt32()) || args[1].toInt32() !== 0) return;
          const caller = this.returnAddress.sub(base).toInt32();
          if (![0x1165978, 0x11659a8, 0x114d340].includes(caller)) return;
          args[1] = ptr(4);
          send({event: 'scout-art-variant-fallback', masterId: args[0].toUInt32(), from: 0, to: 4});
        }
      }));
      hooks.push(Interceptor.attach(base.add(0x1166798), {
        onEnter(args) {
          this.enabled = active; this.output = this.context.x8;
          this.requested = args[2].toInt32();
        },
        onLeave() {
          if (!this.enabled || !stills.length || this.requested < 1 || this.requested > 32) return;
          try {
            // Only fill an empty native vector. c39804 copies each borrowed
            // std::string into C++ allocation, owned by the original caller.
            if (!this.output.readPointer().equals(this.output.add(8).readPointer())) return;
            for (let i = 0; i < this.requested; i++)
              withString(stills[i % stills.length], value => copyAppend(this.output, value));
            send({event: 'scout-art-still-fallback', count: this.requested,
              source: 'bundled-story-images', originalScoutArtwork: false});
          } catch (_) { send({event: 'scout-art-fallback-failed', stage: 'still-vector'}); }
        }
      }));
    } catch (error) { hooks.forEach(hook => hook.detach()); throw error; }
    function begin(masters = [36011]) {
      const files = new NativeFunction(base.add(0x152d564), 'pointer', [])();
      const exists = new NativeFunction(files.readPointer().add(0xe8).readPointer(),
        'bool', ['pointer', 'pointer']);
      const available = path => withString(path, value => Boolean(exists(files, value)));
      variants = new Set(masters.filter(id => Number.isSafeInteger(id) && id > 0 &&
        available('images/character/character_' + id + '_4.png')));
      variantAvailable = variants.size > 0;
      stills = storyPaths.filter(available);
      active = true;
      send({event: 'scout-art-fallback-ready', variantAvailable, availableStoryImages: stills.length});
    }
    return Object.freeze({begin, dispose() {
      active = false; hooks.splice(0).forEach(hook => hook.detach());
    }});
  }
  return Object.freeze({install});
})();
