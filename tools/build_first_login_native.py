"""Stage a fresh-only tutorial mode gate in the pinned V97 ARM split. Never installs."""
import argparse
import hashlib
import io
import json
import re
from pathlib import Path
import zipfile
from elftools.elf.elffile import ELFFile
from p44869_multiplayer_gate import is_signature
from verify_first_login_mode import verify
from verify_tutorial_vector_accumulator import verify as verify_vector

SOURCE_SHA='0cfebbafb9a0bfcf4260f97dd11f7845b7041ae2c5a0a9c532d0c42828e480ed'
GAME_SHA='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
TICK_SHA='a37c442d480d2d5464ae7fafd0396268ee9284205bf4d2c74caed7304a7c2120'
PREFIX='lib/arm64-v8a/'


def exports(raw):
    elf=ELFFile(io.BytesIO(raw))
    return {s.name for s in elf.get_section_by_name('.dynsym').iter_symbols() if s['st_value']}


def restore_story_completion_bridge(boot):
    source=boot.decode('utf-8')
    begin='/* === SAOMD P4.36 REGISTERED MAIN STORY BEGIN === */'
    end='/* === SAOMD P4.36 REGISTERED MAIN STORY END === */'
    if source.count(begin)!=1 or source.count(end)!=1:raise ValueError('expected one story completion bridge')
    start=source.index(begin);stop=source.index(end,start)
    module=source[start:stop]
    marker=begin+'\n'
    original=module[len(marker):].strip()
    if hashlib.sha256(original.encode()).hexdigest()!='f8f450e4b617a1ad0b88dcead0b72c322a2e2f212f485084dd6c0f15b80b8acd':
        raise ValueError('pinned story bridge source differs')
    replacement=Path('client/p436_registered_story_bridge.js').read_text(encoding='utf-8').replace('\r\n','\n')
    return (source[:start]+marker+replacement+'\n'+source[stop:]).encode('utf-8')


def restore_original_tutorial_scout(boot):
    """Patch only the embedded Scout module in the pinned input, preserving other modules."""
    source = boot.decode('utf-8')
    matches = [m for m in re.finditer(r'"(?:[^"\\]|\\.)*"', source)
               if 'scout-list-hook-enter' in m.group()]
    if len(matches) != 1:
        raise ValueError('expected one embedded Scout module')
    match = matches[0]
    module = json.loads(match.group())
    anchor = '      replace(0xdecce0, new NativeCallback((api, requestType) => {'
    if module.count(anchor) != 1:
        raise ValueError('original Scout callback anchor differs')
    replacement = ("      const originalTutorialList = new NativeFunction(base.add(0xdecce0), 'void', ['pointer', 'int']);\n"
        + anchor + "\n        if (requestType === 4) {\n"
        "          if (globalThis.SAOMDTutorialScout && SAOMDTutorialScout.list(api, adapter, bannerImages)) return;\n"
        "          diag('scout-original-tutorial-type4-forwarded');\n"
        "          originalTutorialList(api, requestType);\n          return;\n        }")
    patched = module.replace(anchor, replacement)
    draw_anchor = '      replace(0xded2d8, new NativeCallback((api, masterLotteryId, countType, route, step, other, numbers) => {'
    if patched.count(draw_anchor) != 1:
        raise ValueError('original Scout draw callback anchor differs')
    draw_replacement = ("      const originalTutorialDraw = new NativeFunction(base.add(0xded2d8), 'void', ['pointer', 'int', 'int', 'int', 'int', 'int', 'pointer']);\n"
        + draw_anchor + "\n        if (route === 4) {\n"
        "          if (globalThis.SAOMDTutorialScout && SAOMDTutorialScout.draw(api, masterLotteryId, countType, route, step, other)) return;\n"
        "          diag('scout-original-tutorial-draw-forwarded');\n"
        "          originalTutorialDraw(api, masterLotteryId, countType, route, step, other, numbers);\n"
        "          return;\n        }")
    patched = patched.replace(draw_anchor, draw_replacement)
    source = source[:match.start()] + json.dumps(patched, ensure_ascii=False) + source[match.end():]
    old = "if (info.type !== 2) throw Error('only explicit normal character-banner type 2 is supported');"
    new = "if (info.type !== 2 && !(globalThis.SAOMDTutorialScoutEnabled === true && info.type === 4 && info.id === 4005 && entry.price_list.length === 1 && entry.price_list[0].price === 0)) throw Error('only explicit normal character-banner type 2 is supported');"
    # JSON strings in the pinned boot have no double quotes inside this anchor.
    if source.count(old) != 1: raise ValueError('expected one native banner type guard')
    source=source.replace(old,new)
    image_matches=[m for m in re.finditer(r'"(?:[^"\\]|\\.)*"',source) if 'Invalid dynamic Scout banner image' in m.group()]
    if len(image_matches)!=1:raise ValueError('expected one image routing module')
    image_match=image_matches[0];image_module=json.loads(image_match.group())
    old_path="!path.startsWith('/sdcard/Android/data/com.bandainamcoent.saomdeu/files/')"
    new_path=r"(!path.startsWith('/sdcard/Android/data/com.bandainamcoent.saomdeu/files/') && !(globalThis.SAOMDTutorialScoutEnabled === true && clientId === 4005 && /^\/data\/user\/[0-9]+\/com\.bandainamcoent\.saomdeu\/files\/download\/images\/lottery\/image_lottery_tutorial_4005_s\.png$/.test(path)))"
    if image_module.count(old_path)!=1:raise ValueError('image path guard differs')
    image_module=image_module.replace(old_path,new_path)
    source=source[:image_match.start()]+json.dumps(image_module,ensure_ascii=False)+source[image_match.end():]
    formation_matches=[m for m in re.finditer(r'"(?:[^"\\]|\\.)*"',source) if 'function normalizeGameApi(gameApi,source)' in m.group()]
    if len(formation_matches)!=1:raise ValueError('expected one formation normalization module')
    formation_match=formation_matches[0];formation_module=json.loads(formation_match.group())
    anchor=' function normalizeGameApi(gameApi,source){'
    if formation_module.count(anchor)!=1:raise ValueError('formation normalization anchor differs')
    formation_module=formation_module.replace(anchor,anchor+'\n  if(globalThis.SAOMDTutorialScout)SAOMDTutorialScout.ensureOwners(gameApi);')
    return (source[:formation_match.start()]+json.dumps(formation_module,ensure_ascii=False)+source[formation_match.end():]).encode('utf-8')


def restore_registered_scout_wallet(boot):
    """Use the verified original setter so existing Scout labels refresh too."""
    source=boot.decode('utf-8')
    matches=[m for m in re.finditer(r'"(?:[^"\\]|\\.)*"',source)
             if 'Registered Scout readonly preview failed' in m.group()]
    if len(matches)!=1:raise ValueError('expected one registered Scout module')
    match=matches[0];module=json.loads(match.group())
    old='api.add(0x620).writeS32(value);'
    anchor='  function balance(api,value){'
    if module.count(old)!=1 or module.count(anchor)!=1:
        raise ValueError('registered Scout balance boundary differs')
    module=module.replace(anchor,"  let walletVerified=false;\n  const setDiamondBalance=new NativeFunction(base.add(0xde0810),'void',['pointer','int']);\n"+anchor)
    module=module.replace(old,'walletVerified=true;setDiamondBalance(api,value);')
    gate='return ready&&wallets.has(returnAddress.sub(base).toInt32());'
    if module.count(gate)!=1:raise ValueError('registered Scout wallet gate differs')
    module=module.replace(gate,'return !disposed&&walletVerified&&wallets.has(returnAddress.sub(base).toInt32());')
    return (source[:match.start()]+json.dumps(module,ensure_ascii=False)+source[match.end():]).encode('utf-8')


def build(source,baseline,library,script,output):
    if hashlib.sha256(source.read_bytes()).hexdigest()!=SOURCE_SHA:raise ValueError('wrong V97 split')
    if output.exists():raise FileExistsError('candidate exists')
    proof=verify(library)
    vector_proof=verify_vector(library)
    if hashlib.sha256(baseline.read_bytes()).hexdigest()!=TICK_SHA:
        raise ValueError('working bridge source was not reproduced exactly')
    with zipfile.ZipFile(source) as archive:
        game=archive.read(PREFIX+'libcocos2dcpp.so')
        if hashlib.sha256(game).hexdigest()!=GAME_SHA:raise ValueError('game engine differs')
        output.parent.mkdir(parents=True,exist_ok=True)
        old_tick=archive.read(PREFIX+'libsaomd_party_tick.so')
        if hashlib.sha256(old_tick).hexdigest()!=TICK_SHA:raise ValueError('working bridge differs')
        if exports(library.read_bytes()) != exports(old_tick)|{
            'sl_tutorial_mode','sl_init_tutorial_vector','sl_configure_tutorial_snapshot','sl_restore_tutorial_snapshot',
            'sl_configure_asset_paths','sl_create_name','sl_configure_name_factory','sl_asset_base',
            'sl_configure_asset_diagnostics','sl_lookup_master','sl_manifest_loaded','sl_load_manifest',
            'sl_secondary_party_vector','sl_configure_tutorial_response','sl_request_tutorial','sl_tutorial_resource_root',
            'Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativeTutorialBind',
            'Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativeTutorialResponse',
            'Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativePublishResourceRoot',
            'Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativePublishEligibility'}:
            raise ValueError('unexpected bridge export changes')
        replacements={PREFIX+'libsaomd_party_tick.so':library.read_bytes(),
            PREFIX+'libsaomd_boot.js.so':script.read_bytes()+b'\n'+Path('client/experimental/tutorial_scout.js').read_bytes()+b'\n'+restore_registered_scout_wallet(restore_story_completion_bridge(restore_original_tutorial_scout(archive.read(PREFIX+'libsaomd_boot.js.so'))))}
        with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED) as out:
            for info in archive.infolist():
                if not is_signature(info.filename):out.writestr(info,replacements.get(info.filename,archive.read(info)))
    with zipfile.ZipFile(source) as before,zipfile.ZipFile(output) as after:
        changed=[n for n in before.namelist() if not is_signature(n) and before.read(n)!=after.read(n)]
        if set(changed)!=set(replacements) or after.testzip():raise ValueError('unexpected native candidate changes')
    report=dict(scope='fresh-only-tutorial-mode-candidate',source_sha256=SOURCE_SHA,
        candidate_sha256=hashlib.sha256(output.read_bytes()).hexdigest(),game_sha256=GAME_SHA,
        native_game_changed=False,changed_entries=changed,mode_gate=proof,tutorial_vector=vector_proof,
        original_tick_reproduced_sha256=TICK_SHA,gadget_loader_changed=False,
        existing_accounts_default_offline=True,account_state_changed=False)
    output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8');return report


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for name in ['source','baseline','library','script','output']:p.add_argument('--'+name,type=Path,required=True)
    a=p.parse_args();print(json.dumps(build(a.source,a.baseline,a.library,a.script,a.output),indent=2))
