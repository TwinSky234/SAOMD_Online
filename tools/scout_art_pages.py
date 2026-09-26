"""Bounded original-art browsing. No pool, price or weapon enum is inferred."""
import json
import re
from pathlib import Path

PAGE_SIZE = 12
_TOP = re.compile(r'^(\d+)_scout_top(?:_s)?\.png$')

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
        rows.append(dict(file=row['name'], kind='scout_top',
            image_path='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/historical-assets/' + relative))
    return rows

def _selected(root: Path, page: int):
    if type(page) is not int or page < 1:
        raise ValueError('Art page must be a positive integer')
    rows = _rows(root)
    selected = rows[(page-1)*PAGE_SIZE:page*PAGE_SIZE]
    if not selected:
        raise ValueError(f'Art page must be between 1 and {(len(rows)+PAGE_SIZE-1)//PAGE_SIZE}')
    return selected

def page_entries(root: Path, page: int):
    entries = []
    for offset, row in enumerate(_selected(root,page)):
        entries.append(dict(info=dict(id=600000+(page-1)*PAGE_SIZE+offset, type=2,
            name=row['file'], description='Artwork catalogue only; draw requires verified historical rules.',
            button_image_path='', opened_at=0, closed_at=2147483647, step=0,
            step_type=[], label_image=[], preview_image_path=row['image_path']), item=[],
            price_list=[dict(consume_type=1, consume_master_item_id=0, remain_limit_count=0,
                count_type=1, price=0, bonus_item_id=0)]))
    return entries

def page_manifest(root: Path, page: int):
    result = []
    for offset, row in enumerate(_selected(root,page)):
        match = _TOP.fullmatch(row['file'])
        if not match:
            continue
        result.append(dict(clientId=600000+(page-1)*PAGE_SIZE+offset,
            sourceTargetId=int(match.group(1)), artFile=row['file']))
    return result
