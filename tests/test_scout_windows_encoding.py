"""Exercise the catalogue using Windows' legacy default codepage."""
import json
from pathlib import Path
from tools.scout_art_pages import all_entries, all_manifest, page_entries


def test_japanese_research_and_installed_art_survive_cp1252_default(tmp_path, monkeypatch):
    catalog = tmp_path / 'catalog'
    research = catalog / 'historical_research'
    research.mkdir(parents=True)
    rows = [
        {'kind':'scout_top','file':'20011_scout_top.png','image_path':'/images/20011_scout_top.png'},
        {'kind':'scout_top','file':'20011_scout_top_s.png','image_path':'/images/20011_scout_top_s.png'},
    ]
    # U+FF01 includes byte 0x81 in UTF-8, which is undefined in CP1252.
    data = {'title':'日本語！', 'variants':[{'source_target_id':20011,'art_file':'20011_scout_top_s.png'}]}
    (research/'jp.json').write_text(json.dumps(data,ensure_ascii=False),encoding='utf-8')
    (catalog/'installed_scout_art.json').write_text(json.dumps(rows),encoding='utf-8')
    original = Path.read_text
    def legacy_read(self, encoding=None, errors=None, **kwargs):
        return original(self,encoding=encoding or 'cp1252',errors=errors,**kwargs)
    monkeypatch.setattr(Path,'read_text',legacy_read)
    assert all_manifest(tmp_path)[0]['artFile']=='20011_scout_top_s.png'
    assert all_entries(tmp_path)[0]['info']['preview_image_path'].endswith('_s.png')
    assert len(page_entries(tmp_path,1))==2


def test_extracted_catalogue_unicode_paths_survive_cp1252_default(tmp_path, monkeypatch):
    catalog=tmp_path/'catalog';catalog.mkdir()
    data=[{'kind':'scout_top','name':'20011_scout_top.png',
        'entry':'日本語！/images/lottery/日本語！/20011_scout_top.png'}]
    (catalog/'extracted_art_index.json').write_text(json.dumps(data,ensure_ascii=False),encoding='utf-8')
    original=Path.read_text
    def legacy_read(self,encoding=None,errors=None,**kwargs):
        return original(self,encoding=encoding or 'cp1252',errors=errors,**kwargs)
    monkeypatch.setattr(Path,'read_text',legacy_read)
    assert '日本語！' in all_entries(tmp_path)[0]['info']['preview_image_path']
