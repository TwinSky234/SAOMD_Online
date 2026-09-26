"""Bounded original-art browsing. No pool, price or weapon enum is inferred."""
import json
import re
from pathlib import Path

PAGE_SIZE = 12
_TOP = re.compile(r'^(\d+)_scout_top(?:_s)?\.png$')

# Names below come from the original recovered scout_top artwork itself.
# They label art identity only; they never imply a playable pool/rate contract.
_KNOWN_ART = {
    '20011_scout_top.png': (
        'Start Dash Scout — Launch Event',
        'Verified original Start Dash artwork. Draw availability is controlled separately by verified backend rules.'
    ),
    '20012_scout_top.png': (
        'Start Dash Scout — SAO Saga Rate-Up',
        'Original artwork says SAO saga characters have increased Scout rates. Exact rate-up weights are still under verification.'
    ),
    '20013_scout_top.png': (
        'Start Dash Scout — HF & LS Saga Rate-Up',
        'Original artwork says HF & LS characters have increased Scout rates. Exact rate-up weights are still under verification.'
    ),
    '20014_scout_top.png': (
        'Start Dash Scout — ALO & GGO Saga Rate-Up',
        'Original artwork says ALO & GGO characters have increased Scout rates. Exact rate-up weights are still under verification.'
    ),
    '20021_scout_top.png': (
        'ALfheim Online Reborn — Kirito & Asuna Rate-Up',
        'Recovered ALfheim Online Reborn artwork. Exact pool/rates remain under verification.'
    ),
    '20022_scout_top.png': (
        'ALfheim Online Reborn — Silica/Lisbeth/Sinon Rate-Up',
        'Recovered ALfheim Online Reborn artwork. Exact pool/rates remain under verification.'
    ),
    '20023_scout_top.png': (
        'ALfheim Online Reborn — Water ALO Characters',
        'Verified original ALfheim Online Reborn base artwork. Draw availability is controlled separately by verified backend rules.'
    ),
    '20031_scout_top.png': (
        'Refreshing Wind Bonds — Asuna & Leafa Rate-Up',
        'Original artwork says Asuna and Leafa have increased Scout rates. Exact rate-up redistribution is still under verification.'
    ),
    '20032_scout_top.png': (
        'Refreshing Wind Bonds — Yuuki/Silica/Lisbeth Rate-Up',
        'Original artwork says Yuuki, Silica and Lisbeth have increased Scout rates. Exact rate-up redistribution is still under verification.'
    ),
    '20032_scout_top_s.png': (
        'Refreshing Wind Bonds — Yuuki/Silica/Lisbeth Rate-Up (Alt Layout)',
        'Alternate original layout for the same rate-up variant; draw remains disabled until exact redistribution is verified.'
    ),
    '20033_scout_top.png': (
        'Refreshing Wind Bonds — All Wind Characters',
        'Verified original base Wind-banner artwork. Draw availability is controlled separately by verified backend rules.'
    ),
    '20033_scout_top_s.png': (
        'Refreshing Wind Bonds — All Wind Characters (Alt Layout)',
        'Alternate original layout. The verified live capability is bound to 20033_scout_top.png.'
    ),
    '20034_scout_top_s.png': (
        'Refreshing Wind Bonds — Asuna 4x Rate-Up',
        'Original artwork advertises Asuna hit rate x4; exact normalized weights are still under verification.'
    ),
    '20035_scout_top_s.png': (
        'Refreshing Wind Bonds — Lisbeth 4x Rate-Up',
        'Original artwork advertises Lisbeth hit rate x4; exact normalized weights are still under verification.'
    ),
    '20036_scout_top_s.png': (
        'Refreshing Wind Bonds — Yuuki 4x Rate-Up',
        'Original artwork advertises Yuuki hit rate x4; exact normalized weights are still under verification.'
    ),
    '20037_scout_top_s.png': (
        'Refreshing Wind Bonds — Leafa 4x Rate-Up',
        'Original artwork advertises Leafa hit rate x4; exact normalized weights are still under verification.'
    ),
    '20038_scout_top_s.png': (
        'Refreshing Wind Bonds — Silica 4x Rate-Up',
        'Original artwork advertises Silica hit rate x4; exact normalized weights are still under verification.'
    ),
    '20041_scout_top.png': (
        'VR World Halloween Party — Kirito/Asuna/Sinon Rate-Up',
        'Original Halloween artwork identifies Kirito, Asuna and Sinon as the featured group; exact draw weights remain under verification.'
    ),
    '20041_scout_top_s.png': (
        'VR World Halloween Party — Kirito/Asuna/Sinon Rate-Up (Alt Layout)',
        'Alternate original layout for the same Halloween rate-up variant; draw remains disabled.'
    ),
    '20042_scout_top.png': (
        'VR World Halloween Party — Silica/Lisbeth/Yuuki Rate-Up',
        'Original Halloween artwork identifies Silica, Lisbeth and Yuuki as the featured group; exact draw weights remain under verification.'
    ),
    '20042_scout_top_s.png': (
        'VR World Halloween Party — Silica/Lisbeth/Yuuki Rate-Up (Alt Layout)',
        'Alternate original layout for the same Halloween rate-up variant; draw remains disabled.'
    ),
    '20043_scout_top.png': (
        'VR World Halloween Party — All Halloween Characters',
        'Original base Halloween artwork shows all six new characters. Complete pool and exact four-star split are still under verification.'
    ),
    '20043_scout_top_s.png': (
        'VR World Halloween Party — All Halloween Characters (Alt Layout)',
        'Alternate original layout for the same base Halloween artwork; draw remains disabled.'
    ),
    '21181_scout_top_s.png': (
        'Promised Sword — 6★ Step-Up Mechanics Pilot',
        'Original recovered Promised Sword Step-Up artwork. The v3.3 pilot uses a clearly test-only backend pool/rule contract until the complete historical pool is independently recovered.'
    ),
}


def _rows(root: Path):
    path = root / 'catalog/installed_scout_art.json'
    if path.exists():
        return [r for r in json.loads(path.read_text()) if r['kind'] == 'scout_top']

    index = root / 'catalog/extracted_art_index.json'
    if not index.exists():
        raise ValueError('Missing Scout art catalogue')

    rows = []
    for row in json.loads(index.read_text()):
        if row['kind'] != 'scout_top':
            continue
        relative = 'images/' + row['entry'].split('/images/', 1)[1]
        rows.append(dict(
            file=row['name'],
            kind='scout_top',
            image_path='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/historical-assets/' + relative,
        ))
    return rows


def _selected(root: Path, page: int):
    if type(page) is not int or page < 1:
        raise ValueError('Art page must be a positive integer')

    rows = _rows(root)
    selected = rows[(page - 1) * PAGE_SIZE:page * PAGE_SIZE]
    if not selected:
        raise ValueError(
            f'Art page must be between 1 and {(len(rows) + PAGE_SIZE - 1) // PAGE_SIZE}'
        )
    return selected



def _all_selected(root: Path):
    """Return one canonical recovered artwork identity per playable Scout source."""
    rows = _rows(root)
    # Alternate artwork recorded by historical research is presentation-only for
    # the same source target. Keep the primary file so live mode doesn't show
    # duplicate Scout contracts.
    aliases = set()
    primary = {}
    research = root / 'catalog' / 'historical_research'
    if research.exists():
        for path in research.glob('*.json'):
            raw = json.loads(path.read_text())
            for variant in raw.get('variants', []):
                sid = variant.get('source_target_id')
                art = variant.get('art_file')
                if isinstance(sid, int) and isinstance(art, str):
                    primary[sid] = art
                    for alt in variant.get('alternate_art_files', []):
                        if isinstance(alt, str):
                            aliases.add((sid, alt))
    result = []
    seen = set()
    for row in rows:
        match = _TOP.fullmatch(row['file'])
        if not match:
            continue
        sid = int(match.group(1))
        if (sid, row['file']) in aliases and primary.get(sid) != row['file']:
            continue
        key = (sid, row['file'])
        if key in seen:
            continue
        seen.add(key)
        result.append(row)
    return result


def all_entries(root: Path):
    entries = []
    for offset, row in enumerate(_all_selected(root)):
        label, description = _KNOWN_ART.get(
            row['file'],
            (row['file'], 'Recovered original Scout artwork; gameplay rules are supplied by the hosted backend.'),
        )
        entries.append(dict(
            info=dict(
                id=600000 + offset,
                type=2,
                name=label,
                description=description,
                button_image_path='',
                opened_at=0,
                closed_at=2147483647,
                step=0,
                step_type=[],
                label_image=[],
                preview_image_path=row['image_path'],
            ),
            item=[],
            price_list=[dict(
                consume_type=1,
                consume_master_item_id=0,
                remain_limit_count=0,
                count_type=1,
                price=0,
                bonus_item_id=0,
            )],
        ))
    return entries


def all_manifest(root: Path):
    result = []
    for offset, row in enumerate(_all_selected(root)):
        match = _TOP.fullmatch(row['file'])
        if not match:
            continue
        result.append(dict(
            clientId=600000 + offset,
            sourceTargetId=int(match.group(1)),
            artFile=row['file'],
        ))
    return result


def page_entries(root: Path, page: int):
    entries = []
    for offset, row in enumerate(_selected(root, page)):
        label, description = _KNOWN_ART.get(
            row['file'],
            (row['file'], 'Artwork catalogue only; draw requires verified historical rules.'),
        )
        entries.append(dict(
            info=dict(
                id=600000 + (page - 1) * PAGE_SIZE + offset,
                type=2,
                name=label,
                description=description,
                button_image_path='',
                opened_at=0,
                closed_at=2147483647,
                step=0,
                step_type=[],
                label_image=[],
                preview_image_path=row['image_path'],
            ),
            item=[],
            price_list=[dict(
                consume_type=1,
                consume_master_item_id=0,
                remain_limit_count=0,
                count_type=1,
                price=0,
                bonus_item_id=0,
            )],
        ))
    return entries


def page_manifest(root: Path, page: int):
    result = []
    for offset, row in enumerate(_selected(root, page)):
        match = _TOP.fullmatch(row['file'])
        if not match:
            continue
        result.append(dict(
            clientId=600000 + (page - 1) * PAGE_SIZE + offset,
            sourceTargetId=int(match.group(1)),
            artFile=row['file'],
        ))
    return result
