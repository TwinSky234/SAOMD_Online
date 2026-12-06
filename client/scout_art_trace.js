/* Read-only, build-555 Scout artwork diagnostics. Enabled only by result preview. */
'use strict';
globalThis.SAOMDScoutArtTrace = (() => {
  function install(base) {
    let active = false, remaining = 80;
    const listeners = [];
    function report(event, data) {
      if (active && remaining-- > 0) send(Object.assign({event}, data));
    }
    function string(p) {
      const tag = p.readU8();
      const length = tag & 1 ? p.add(8).readU64().toNumber() : tag >>> 1;
      if (length > 1024) throw Error('asset path exceeds diagnostic limit');
      return length ? (tag & 1 ? p.add(16).readPointer() : p.add(1)).readUtf8String(length) : '';
    }
    function assetPath(value) {
      // Do not emit arbitrary filesystem paths, account data or pointer values.
      const match = value.match(/(?:^|\/)(images\/(?:character|lottery\/still)\/[A-Za-z0-9_./-]+)$/);
      return match ? match[1] : null;
    }
    function guarded(callback) {
      try { callback(); }
      catch (_) { report('scout-art-trace-read-failed', {}); }
    }
    try {
      listeners.push(Interceptor.attach(base.add(0xfbacf4), {
        onEnter(args) {
          this.enabled = active;
          if (!this.enabled) return;
          this.master = args[0].toUInt32(); this.variant = args[1].toInt32();
          this.output = this.context.x8;
        },
        onLeave() {
          if (!this.enabled) return;
          guarded(() => report('scout-art-character-path', {masterId: this.master,
            variant: this.variant, path: assetPath(string(this.output))}));
        }
      }));
      listeners.push(Interceptor.attach(base.add(0x1166798), {
        onEnter(args) {
          this.enabled = active;
          if (!this.enabled) return;
          this.category = args[1].toInt32(); this.requested = args[2].toInt32();
          this.output = this.context.x8;
        },
        onLeave() {
          if (!this.enabled) return;
          guarded(() => {
            const begin = this.output.readPointer(), end = this.output.add(8).readPointer();
            const bytes = end.sub(begin).toInt32();
            if (bytes < 0 || bytes % 24 || bytes > 64 * 24) throw Error('invalid still vector');
            const paths = [];
            for (let offset = 0; offset < bytes; offset += 24)
              paths.push(assetPath(string(begin.add(offset))));
            report('scout-art-still-selection', {category: this.category,
              requested: this.requested, count: paths.length, paths});
          });
        }
      }));
    } catch (error) { listeners.forEach(listener => listener.detach()); throw error; }
    function begin() {
      active = true;
      guarded(() => {
        const files = new NativeFunction(base.add(0x152d564), 'pointer', [])();
        const exists = new NativeFunction(files.readPointer().add(0xe8).readPointer(),
          'bool', ['pointer', 'pointer']);
        for (const path of ['images/character/character_36011.png',
          'images/character/character_36011_4.png', 'images/character/no_image.png']) {
          const bytes = Memory.allocUtf8String(path), value = Memory.alloc(24);
          value.writeByteArray(new Array(24).fill(0));
          value.writeU64((Math.ceil((path.length + 1) / 16) * 16) | 1);
          value.add(8).writeU64(path.length); value.add(16).writePointer(bytes);
          report('scout-art-file-exists', {path, exists: Boolean(exists(files, value))});
        }
      });
    }
    return Object.freeze({begin, dispose() {
      active = false; listeners.splice(0).forEach(listener => listener.detach());
    }});
  }
  return Object.freeze({install});
})();
