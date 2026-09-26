"""Bounded original-art browsing. No pool, price or weapon enum is inferred."""
import json
from pathlib import Path

PAGE_SIZE = 12

def page_entries(root: Path, page: int):
    if type(page) is not int or page < 1:
        raise ValueError('Art page must be a positive integer')
    path = root / 'catalog/installed_scout_art.json'
    if path.exists():
        rows = [r for r in json.loads(path.read_text()) if r['kind'] == 'scout_top']
    else:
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
    selected = rows[(page-1)*PAGE_SIZE:page*PAGE_SIZE]
    if not selected:
        raise ValueError(f'Art page must be between 1 and {(len(rows)+PAGE_SIZE-1)//PAGE_SIZE}')
    entries = []
    for offset, row in enumerate(selected):
        entries.append(dict(info=dict(id=600000+(page-1)*PAGE_SIZE+offset, type=2,
            name=row['file'], description='Artwork catalogue only; draws disabled.',
            button_image_path='', opened_at=0, closed_at=2147483647, step=0,
            step_type=[], label_image=[], preview_image_path=row['image_path']), item=[],
            price_list=[dict(consume_type=1, consume_master_item_id=0, remain_limit_count=0,
                count_type=1, price=0, bonus_item_id=0)]))
    return entries
