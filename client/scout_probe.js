/* Observation only: build-555 ARM64. Never replaces a function or a return value. */
'use strict';
const TEXT = {offset: 0x987c10, size: 0x11c0850};
const transportScopes = new Map();
const responseScopes = new Map();
const seen = new Set();
let listeners = [];
let installed = false;

function emit(event, details = {}) {
  send({event, ...details});
}
function stdString(p, limit = 65536) {
  const tag = p.readU8();
  const long = (tag & 1) !== 0;
  const length = long ? p.add(8).readU64().toNumber() : tag >>> 1;
  if (!Number.isSafeInteger(length) || length < 0 || length > limit) throw Error('string length rejected');
  const data = long ? p.add(16).readPointer() : p.add(1);
  return length === 0 ? '' : data.readUtf8String(length);
}
function scoutRoute(route) {
  return /^lottery\/(active-list(?:\/\d+)?|character\/detail\/\d+|equipment\/detail\/\d+|draw|tutorial-draw|tutorial-equipment-draw|bonus-draw|medal-draw|event-draw|selection-character-draw|selection-equipment-draw)$/.test(route);
}
function shape(value, depth = 0) {
  if (depth > 5) return 'depth-limit';
  if (value === null) return 'null';
  if (Array.isArray(value)) return {type: 'array', length: value.length, sample: value.slice(0, 1).map(v => shape(v, depth + 1))};
  if (typeof value === 'object') {
    const result = {};
    for (const key of Object.keys(value).slice(0, 64)) {
      if (/token|password|secret|authorization|cookie|session/i.test(key)) continue;
      result[key] = shape(value[key], depth + 1);
    }
    return result;
  }
  return typeof value;
}
function attempt(label, action) {
  try { action(); } catch (_) { emit('read-failed', {hook: label}); }
}
function enterScope(map, id, value) {
  const stack = map.get(id) || [];
  stack.push(value); map.set(id, stack);
}
function leaveScope(map, id) {
  const stack = map.get(id);
  if (stack) { stack.pop(); if (!stack.length) map.delete(id); }
}
function scope(map, id) {
  const stack = map.get(id); return stack && stack[stack.length - 1];
}
function install(module) {
  if (installed || module.name !== 'libcocos2dcpp.so') return;
  if (Process.arch !== 'arm64' || Process.pointerSize !== 8) {
    emit('unsupported-architecture', {architecture: Process.arch}); return;
  }
  // Host checks the whole executable section before any interception is installed.
  send({event: 'verify-text'}, module.base.add(TEXT.offset).readByteArray(TEXT.size));
  let approved = false;
  recv('text-verdict', message => { approved = message.accepted === true; }).wait();
  if (!approved) { emit('fingerprint-rejected'); return; }
  const base = module.base;
  if (globalThis.SAOMDNativeCodec) {
    try { send(globalThis.SAOMDNativeCodec.selfTest(base)); }
    catch (error) {
      emit('native-codec-test', {accepted: false, reason: String(error.message)});
      return;
    }
  }
  let preview = null;
  function attach(offset, callbacks) {
    listeners.push(Interceptor.attach(base.add(offset), callbacks));
  }
  try {
    if (!globalThis.SAOMDScoutPreview) attach(0xba3f5c, {
      onEnter() { this.caller = this.returnAddress.sub(base).toString(); },
      onLeave(value) {
        const key = this.caller + ':' + value.toInt32();
        if (seen.size < 100 && !seen.has(key)) {
          seen.add(key); emit('offline-check', {caller: this.caller, value: value.toInt32()});
        }
      }
    });
    attach(0xdce210, {
      onLeave(result) { attempt('driver-factory', () => {
        if (result.isNull()) return;
        const driver = result.add(0x10).readPointer();
        if (driver.isNull()) return;
        const table = driver.readPointer().sub(base).toString();
        if (!seen.has('driver:' + table)) {
          seen.add('driver:' + table);
          emit('selected-driver', {vtable: table, driver: table === '0x2203158' ? 'DummyDriver' : table === '0x2203a48' ? 'RealDriver' : 'unknown'});
        }
      }); }
    });
    if (!globalThis.SAOMDScoutPreview) attach(0xdecce0, {onEnter(args) { emit('scout-list-enter', {type: args[1].toInt32()}); }});
    if (!globalThis.SAOMDScoutPreview) attach(0xded2d8, {onEnter(args) {
      emit('scout-draw-enter', {masterLotteryId: args[1].toUInt32(), countType: args[2].toInt32(), routeType: args[3].toInt32(), step: args[4].toUInt32()});
    }});
    // Adjacent one-instruction dummy scout methods are intentionally not hooked:
    // Interceptor trampolines could overlap. Observe dispatch at their callers.
    attach(0xe42e64, {
      onEnter(args) {
        this.scoped = false;
        attempt('transport', () => {
          const route = stdString(args[3], 512);
          if (!scoutRoute(route)) return;
          this.scoped = true; enterScope(transportScopes, this.threadId, route);
          emit('scout-transport', {route, requestType: args[0].toInt32()});
        });
      },
      onLeave() { if (this.scoped) leaveScope(transportScopes, this.threadId); }
    });
    attach(0xfc0630, {
      onEnter() { this.route = scope(transportScopes, this.threadId); this.output = this.context.x8; },
      onLeave() {
        if (this.route) attempt('request-json', () => emit('scout-request-shape', {route: this.route, fields: shape(JSON.parse(stdString(this.output)))}));
      }
    });
    attach(0x1335974, {
      onEnter() { enterScope(responseScopes, this.threadId, true); emit('draw-response-enter'); },
      onLeave() { leaveScope(responseScopes, this.threadId); emit('draw-response-leave'); }
    });
    for (const [kind, offset] of [['int',0xfcff30],['uint',0xfcff70],['bool',0xfd0194],['map',0xfd020c],['list',0xfd01d4]]) {
      attach(offset, {onEnter(args) {
        if (scope(responseScopes, this.threadId)) attempt('response-field', () => {
          const key = stdString(args[1], 128);
          if (!/^[a-z][a-z0-9_]*$/.test(key) || /token|password|secret|session|cookie/.test(key)) return;
          emit('draw-response-field', {key, kind});
        });
      }});
    }
    if (globalThis.SAOMDNativeLottery) {
      try { send(SAOMDNativeLottery.selfTest(base, SAOMDNativeCodec.create(base))); }
      catch (error) {
        emit('native-banner-test', {accepted: false, reason: String(error.message)});
        throw error;
      }
    }
    if (globalThis.SAOMDNativeScoutResult) {
      try { send(SAOMDNativeScoutResult.selfTest(base, SAOMDNativeCodec.create(base))); }
      catch (error) {
        emit('native-scout-result-test', {accepted: false, reason: String(error.message)});
        throw error;
      }
    }
    if (globalThis.SAOMDScoutPreview) preview = SAOMDScoutPreview.install(base);
    installed = true;
    emit('probe-ready', {build: 555, mode: globalThis.SAOMDScoutLive ? 'hosted-scout' : globalThis.SAOMDScoutPreview ? 'local-scout-preview' : 'observe-only'});
  } catch (_) {
    if (preview) preview.dispose();
    for (const listener of listeners) listener.detach();
    listeners = []; emit('hook-installation-failed');
  }
}
// Kept reachable so observation remains active for late module loading.
const moduleObserver = Process.attachModuleObserver({onAdded(module) { attempt('module-load', () => install(module)); }});
