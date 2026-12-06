import json
from pathlib import Path
import pytest
from tools.scout_release_schedule import load_schedule, is_released, scheduled_catalogue, timestamp


def write_schedule(path, start=None, end=None):
    path.write_text(json.dumps({'version':1, 'banners':{'20011':{
        'starts_at':start, 'ends_at':end}}}))
    return load_schedule(path)


def test_window_boundaries_and_singapore_offset(tmp_path):
    windows=write_schedule(tmp_path/'s.json','2026-10-01T10:00:00+08:00','2026-10-08T10:00:00+08:00')
    start=timestamp('2026-10-01T02:00:00Z');end=timestamp('2026-10-08T02:00:00Z')
    assert not is_released(windows,20011,start-1)
    assert is_released(windows,20011,start)
    assert is_released(windows,20011,end-1)
    assert not is_released(windows,20011,end)
    assert not is_released(windows,20012,start)


@pytest.mark.parametrize('start,end',[(None,None),('2026-10-01T00:00:00Z',None),(None,'2026-10-08T00:00:00Z')])
def test_unscheduled_or_incomplete_windows_are_hidden(tmp_path,start,end):
    assert write_schedule(tmp_path/'s.json',start,end)=={}
    assert load_schedule(tmp_path/'missing.json')=={}


@pytest.mark.parametrize('start,end',[
    ('2026-10-01T10:00:00','2026-10-08T10:00:00+08:00'),
    ('2026-10-08T10:00:00Z','2026-10-01T10:00:00Z'),
    ('invalid','2026-10-08T10:00:00Z'),
])
def test_invalid_dates_are_rejected(tmp_path,start,end):
    with pytest.raises(ValueError):write_schedule(tmp_path/'s.json',start,end)


def test_configured_catalogue_preserves_ids_and_has_no_page_limit():
    entries=[{'info':{'id':600000+i}} for i in range(50)]
    manifest=[{'clientId':600000+i,'sourceTargetId':20000+i} for i in range(50)]
    windows={20000+i:(0,2147483647) for i in range(3,50)}
    visible,meta=scheduled_catalogue(entries,manifest,windows)
    assert len(visible)==len(meta)==47
    assert visible[0]['info']['id']==meta[0]['clientId']==600003


def test_initial_schedule_covers_all_recovered_identities_without_invented_dates():
    root=Path(__file__).resolve().parents[1]
    raw=json.loads((root/'catalog/scout_release_schedule.json').read_text())
    assert len(raw['banners'])==539
    assert load_schedule()=={}
