"""Build an explicitly reconstructed archived weapon pool, not official server data.

Reads factual names/rarities from S'argo; does not copy simulator implementation.
Every resulting ID must resolve uniquely in the pinned original iOS master.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / 'tools')]
from flatbuffer import Decoder

EQUIPMENT_SHA = '749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
# Explicit transcription differences; no fuzzy name or rarity matching.
ALIASES = {
    'Elucidator x Dark Repulser': 'Elucidator & Dark Repulsor',
    'Hectate II': 'Hecate II',
    'Q. Knightsword x B. Gemsword': 'Q. Knightsword & B. Gemsword',
}

def revision(repo):
    return subprocess.check_output(['git', '-C', str(repo), 'rev-parse', 'HEAD'], text=True).strip()

def build(ipa, data_repo, code_repo):
    with zipfile.ZipFile(ipa) as z:
        raw = z.read('Payload/QAGL.app/en/data/equipment.bin')
    if hashlib.sha256(raw).hexdigest() != EQUIPMENT_SHA:
        raise ValueError('Unexpected original equipment master')
    masters = Decoder(raw, json.loads((ROOT / 'fb/equipment.schema').read_text())).decode()['equipments']
    banner = ET.parse(data_repo / 'data/Banners.xml').getroot().find("Banner[@id='1']")
    if banner is None or banner.findtext('wepType') != '0':
        raise ValueError('Expected archived normal Start Dash weapon pool')
    names = {4: [r.attrib['name'] for r in banner.findall('Weapon')]}
    for tier, rarity in [('Copper', 2), ('Silver', 3)]:
        source = code_repo / f'src/main/java/io/github/spugn/Sargo/Objects/{tier}Weapon.java'
        names[rarity] = re.findall(r'names.add\("([^"]+)"\)', source.read_text())
    groups = []
    for rarity, basis_points in [(2, 7100), (3, 2500), (4, 400)]:
        pool = []
        if not names[rarity] or len(set(names[rarity])) != len(names[rarity]):
            raise ValueError('Empty or duplicate archive pool')
        for archived in names[rarity]:
            name = ALIASES.get(archived, archived) + f' R{rarity}'
            matches = [r for r in masters if r['name'] == name and r['rarity'] == rarity]
            if len(matches) != 1:
                raise ValueError(f'Ambiguous or missing original weapon: {archived!r}')
            r = matches[0]
            if r['category'] < 1 or r['category'] > 9:
                raise ValueError('Archive entry is not a weapon')
            pool.append({'equipmentId': r['id'], 'name': r['name'],
                         'archivedName': archived, 'rarity': rarity, 'category': r['category']})
        groups.append({'rarity': rarity, 'basisPoints': basis_points,
                       'withinTier': 'uniform', 'weapons': pool})
    ids = [r['equipmentId'] for g in groups for r in g['weapons']]
    if len(set(ids)) != len(ids):
        raise ValueError('Duplicate original equipment IDs')
    return {
        'schema': 1, 'id': 'archived-start-dash-weapons-v1',
        'ruleStatus': 'archived-reconstruction-not-verified-official-server',
        'title': 'Start Dash Weapons (Archive Reconstruction)',
        'single': {'count': 1, 'diamonds': 15}, 'multi': {'count': 11, 'diamonds': 150},
        'guaranteedRarity': None, 'duplicatePolicy': 'separate-owned-equipment-instance',
        'equipmentMasterSha256': EQUIPMENT_SHA,
        'sources': [
            {'repository': 'https://github.com/Expugn/S-argo_Data_v2', 'revision': revision(data_repo),
             'paths': ['data/Banners.xml', 'data/new_Settings_(2.5).xml']},
            {'repository': 'https://github.com/Expugn/S-argo', 'revision': revision(code_repo),
             'paths': ['src/main/java/io/github/spugn/Sargo/Objects/CopperWeapon.java',
                       'src/main/java/io/github/spugn/Sargo/Objects/SilverWeapon.java',
                       'src/main/java/io/github/spugn/Sargo/WeaponScout/WeaponScout.java']},
        ],
        'groups': groups,
    }

if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('--ipa', type=Path, required=True)
    p.add_argument('--data-repo', type=Path, required=True)
    p.add_argument('--code-repo', type=Path, required=True)
    p.add_argument('--out', type=Path, required=True)
    a = p.parse_args()
    result = build(a.ipa, a.data_repo, a.code_repo)
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps({'weapons': sum(len(g['weapons']) for g in result['groups']),
                      'tiers': {g['rarity']: len(g['weapons']) for g in result['groups']},
                      'sha256': hashlib.sha256(a.out.read_bytes()).hexdigest()}))
