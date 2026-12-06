/* Local result-screen fixture. Does not invoke GameApi draw completion. */
'use strict';
globalThis.SAOMDScoutResultPreview = (() => {
  function create(base) {
    const state = SAOMDNativePlayerState.create(base);
    const records = SAOMDNativeScoutResult.create(base, SAOMDNativeCodec.create(base));
    const emit = new NativeFunction(base.add(0xdd8f04), 'void',
      ['pointer', 'pointer', 'pointer', 'int', 'int', 'pointer', 'int']);
    const art = globalThis.SAOMDScoutArtTrace ? SAOMDScoutArtTrace.install(base) : null;
    const artFix = globalThis.SAOMDScoutArtFix ? SAOMDScoutArtFix.install(base) : null;
    let used = false;
    function run(api, banner, countType, route, step, other, numbersCount) {
      if (used) throw Error('one result-screen fixture per app launch');
      if (banner !== 555001 || countType !== 1 || route !== 2 || step !== 0 || other !== 0 || numbersCount !== 0)
        throw Error('result preview supports only the single normal Scout button');
      const before = state.capture(api);
      const local = before.characters.find(c => c.master_character_id === 12001);
      if (!local) throw Error('verified duplicate-preview character is missing');
      // [Former Beta Tester] Kirito is a launch-era 2-star already present in the
      // offline roster.  The original protocol converts a duplicate 2-star into
      // one Holy Hacking Crystal (master item 2003).
      const item = {master_data_id: local.master_character_id, user_data_id: local.id,
        id: local.id, master_character_id: local.master_character_id, level: local.level,
        character_replace_item_id: 2003, item_type: 1, amount: 1, total: 1,
        animation_rarity: 2, replace_item_amount: 1, is_new: false, is_evolution: false};
      const owner = records.parse([item]);
      try {
        const result = Memory.alloc(0x80); result.writeByteArray(new Array(0x80).fill(0));
        for (const offset of [0, 8, 16])
          result.add(offset).writePointer(owner.vector.add(offset).readPointer());
        result.add(0x20).writeS32(before.gameApiDiamonds);
        result.add(0x28).writeU32(banner);
        result.add(0x2c).writeS32(countType);
        const name = 'GameApiEvent::drawLotteryEventName';
        const nameBytes = Memory.allocUtf8String(name);
        const nameString = Memory.alloc(24); nameString.writeByteArray(new Array(24).fill(0));
        nameString.writeU64((Math.ceil((name.length + 1) / 16) * 16) | 1);
        nameString.add(8).writeU64(name.length); nameString.add(16).writePointer(nameBytes);
        const message = Memory.alloc(24); message.writeByteArray(new Array(24).fill(0));
        used = true;
        if (art) art.begin();
        if (artFix) artFix.begin([local.master_character_id]);
        // The immediate (w4=0) event has the same borrowed lifetime as the native
        // parser's stack result. Listeners must copy anything retained after return.
        send({event: 'scout-preview-result-fixture-start', masterId: local.master_character_id,
          localOwnedId: local.id, localLevel: local.level,
          source: 'existing-offline-character-duplicate', backendDraw: false,
          isNew: false, replacementItemId: 2003, replacementAmount: 1});
        emit(ptr(0), nameString, result, 1, 0, message, 0);
        const after = state.capture(api);
        const unchanged = before.gameApiDiamonds === after.gameApiDiamonds &&
          JSON.stringify(before.characters) === JSON.stringify(after.characters);
        send({event: 'scout-preview-result-fixture-return', identitiesLevelsAndWalletUnchanged: unchanged});
        if (!unchanged) throw Error('client identity, level or wallet changed during result event');
      } finally { owner.dispose(); }
    }
    return Object.freeze({run, dispose() { if (art) art.dispose(); if (artFix) artFix.dispose(); }});
  }
  return Object.freeze({create});
})();
