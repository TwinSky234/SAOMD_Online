"""Read-only provenance for onboarding, initial missions and original gift routes.

Does not grant rewards, mark quests, install APKs or infer server response schemas.
Build510 APK evidence and build555 runtime evidence are explicitly separate.
"""
import argparse
import hashlib
import json
import sys
import zipfile
from pathlib import Path
from elftools.elf.elffile import ELFFile
from audit_online_feature_surface import audit as audit_original
from flatbuffer import Decoder
from ccz import decode as decode_ccz
from p436_story_master_contract import appearance_rows

ENGINE_SHA = '16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))  # Decoder's existing fb.fb string-key module.


def audit(apk, engine, store):
    original = audit_original(apk)
    if hashlib.sha256(engine.read_bytes()).hexdigest() != ENGINE_SHA:
        raise ValueError('unexpected build555 engine')
    with engine.open('rb') as stream:
        elf = ELFFile(stream)

        def read(address, count):
            for segment in elf.iter_segments():
                start = segment['p_vaddr']
                if segment['p_type'] == 'PT_LOAD' and start <= address and address + count <= start + segment['p_filesz']:
                    return segment.data()[address-start:address-start+count]
            raise ValueError('unmapped original code')

        branches = [(0xe90cc4, 0xe90374), (0xe903e0, 0xdeea58), (0xe8faa0, 0xfc5670)]
        for site, expected in branches:
            word = int.from_bytes(read(site, 4), 'little')
            if word >> 26 not in (0b000101, 0b100101):
                raise ValueError('original branch instruction differs')
            delta = word & 0x3ffffff
            if delta & 0x2000000:
                delta -= 0x4000000
            if site + delta * 4 != expected:
                raise ValueError('original branch target differs')
        if read(0x1b8f314, 15) != b'tutorial/clear\0':
            raise ValueError('original tutorial endpoint differs')
        # This identifies an Adjust analytics token, not a progression script.
        token = b'clear_tutorial_{}_eu\0'
        if read(0x1bae005, len(token)) != token:
            raise ValueError('original tutorial analytics token differs')

    town_sha = '52fe04cc521d3bd7190ff951ecb1abb206b3fb426640f76c7d959584167c9fc6'
    town_raw = (store / 'objects' / town_sha[:2] / town_sha).read_bytes()
    if hashlib.sha256(town_raw).hexdigest() != town_sha:
        raise ValueError('recovered original Town button payload differs')
    with zipfile.ZipFile(apk) as archive:
        meta = json.loads(archive.read('assets/en/project.manifest'))['assets']['data/town_object_button.bin']
    if len(town_raw) != meta['size'] or hashlib.md5(town_raw).hexdigest() != meta['md5']:
        raise ValueError('Town button payload does not match original APK manifest')
    town = Decoder(decode_ccz(town_raw), json.loads((ROOT / 'fb/town_object_button.schema').read_text())).decode()

    hashes = {}

    def decode(name):
        path = ROOT / 'split_InstallTimeAssetPack' / 'assets' / (name + '.bin')
        data = path.read_bytes()
        hashes[name] = hashlib.sha256(data).hexdigest()
        schema = json.loads((ROOT / 'fb' / (name + '.schema')).read_text())
        return Decoder(data, schema).decode()

    missions = {r['master_mission_id']: r for r in decode('mission')['missions']}
    rewards = {r['group_id']: r['contents'] for r in decode('reward_content')['items']}
    expected = {101: (940105, 3, 0, 5), 801: (940101, 3, 0, 1), 1001: (9402101, 101, 101, 1)}
    initial = []
    for mission_id, (group, kind, reward_id, amount) in expected.items():
        mission = missions[mission_id]
        contents = rewards[group]
        if mission['reward_id'] != group or len(contents) != 1:
            raise ValueError('initial mission reward group differs')
        reward = contents[0]
        if (reward['reward_type'], reward['reward_id'], reward['amount']) != (kind, reward_id, amount):
            raise ValueError('initial mission reward differs')
        initial.append({'mission': mission, 'reward': reward})
    return {
        'scope': 'read-only-tutorial-progress-and-initial-missions',
        'original_build510_apk_sha256': original['apkSha256'],
        'runtime_build555_engine_sha256': ENGINE_SHA,
        'runtime_master_sha256': hashes,
        'tutorial_clear_path_build555': {
            'intro_terminal_branch': '0xe90cc4', 'request': '0xdeea58',
            'endpoint': 'tutorial/clear', 'listener': '0xe8f7e8',
            'success_flag_setter_call': '0xe8faa0',
            'analytics_token_format': 'clear_tutorial_{}_eu',
            'server_progression_transition_verified': False,
        },
        'early_main_story_appearance_build555': [r for r in appearance_rows() if r['quest_id'] in (1001001, 1002001)],
        'mission_unlock_quest_id_build555': 1002001,
        'initial_mission_rewards_build555': initial,
        'original_build510_town_button_sha256': town_sha,
        'original_build510_town_buttons': town['town_object_buttons'],
        'original_build510_request_candidates': [r for r in original['requestStringCandidates'] if r['text'].split('/')[0] in ('mission', 'gifts', 'tutorial')],
        'original_build510_ui_candidates': [p for p in original['uiSceneAssets'] if any(k in p for k in ('mission', 'gift', 'town', 'receive'))],
        'limits': [
            'Strings and UI files do not establish response schemas or server implementation.',
            'Runtime build555 RVAs must never be applied to original build510 ARMv7.',
            'Reference screenshots require completed Chapter 1, Chapter 2 and later Mission access; no unobserved battle clear may be fabricated.',
            'Claim All receipt, Gift Box expiry/claim flow and all three Town shortcuts still require integration and live validation.',
        ],
        'account_writes': 0, 'device_writes': 0, 'reward_grants': 0,
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('apk', 'engine', 'store', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args()
    result = audit(args.apk, args.engine, args.store)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open('x', encoding='utf-8') as stream:
        json.dump(result, stream, indent=2)
        stream.write('\n')
    print(json.dumps({'missions_verified': len(result['initial_mission_rewards_build555']), 'original_routes': len(result['original_build510_request_candidates']), 'original_ui_candidates': len(result['original_build510_ui_candidates']), 'writes': 0}))
