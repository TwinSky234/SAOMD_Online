from pathlib import Path

from tools.scout_art_pages import all_entries, all_manifest, page_entries, page_manifest

ROOT = Path(__file__).resolve().parents[1]


def test_page_one_uses_verified_early_banner_labels_without_enabling_rates():
    entries = page_entries(ROOT, 1)
    assert len(entries) == 12
    assert entries[0]['info']['name'] == 'Start Dash Scout — Launch Event'
    assert entries[1]['info']['name'] == 'Start Dash Scout — SAO Saga Rate-Up'
    assert entries[2]['info']['name'] == 'Start Dash Scout — HF & LS Saga Rate-Up'
    assert entries[3]['info']['name'] == 'Start Dash Scout — ALO & GGO Saga Rate-Up'
    assert entries[4]['info']['name'] == 'ALfheim Online Reborn — Kirito & Asuna Rate-Up'
    assert entries[5]['info']['name'] == 'ALfheim Online Reborn — Silica/Lisbeth/Sinon Rate-Up'
    assert entries[6]['info']['name'] == 'ALfheim Online Reborn — Water ALO Characters'
    assert entries[7]['info']['name'] == 'Refreshing Wind Bonds — Asuna & Leafa Rate-Up'
    assert entries[8]['info']['name'] == 'Refreshing Wind Bonds — Yuuki/Silica/Lisbeth Rate-Up'
    assert entries[10]['info']['name'] == 'Refreshing Wind Bonds — All Wind Characters'
    assert 'under verification' in entries[1]['info']['description']
    assert 'verified backend rules' in entries[6]['info']['description']
    assert entries[1]['price_list'][0]['price'] == 0
    assert entries[6]['price_list'][0]['price'] == 0
    assert entries[10]['price_list'][0]['price'] == 0


def test_page_one_manifest_keeps_exact_art_identity():
    manifest = page_manifest(ROOT, 1)
    assert manifest[:12] == [
        {'clientId': 600000, 'sourceTargetId': 20011, 'artFile': '20011_scout_top.png'},
        {'clientId': 600001, 'sourceTargetId': 20012, 'artFile': '20012_scout_top.png'},
        {'clientId': 600002, 'sourceTargetId': 20013, 'artFile': '20013_scout_top.png'},
        {'clientId': 600003, 'sourceTargetId': 20014, 'artFile': '20014_scout_top.png'},
        {'clientId': 600004, 'sourceTargetId': 20021, 'artFile': '20021_scout_top.png'},
        {'clientId': 600005, 'sourceTargetId': 20022, 'artFile': '20022_scout_top.png'},
        {'clientId': 600006, 'sourceTargetId': 20023, 'artFile': '20023_scout_top.png'},
        {'clientId': 600007, 'sourceTargetId': 20031, 'artFile': '20031_scout_top.png'},
        {'clientId': 600008, 'sourceTargetId': 20032, 'artFile': '20032_scout_top.png'},
        {'clientId': 600009, 'sourceTargetId': 20032, 'artFile': '20032_scout_top_s.png'},
        {'clientId': 600010, 'sourceTargetId': 20033, 'artFile': '20033_scout_top.png'},
        {'clientId': 600011, 'sourceTargetId': 20033, 'artFile': '20033_scout_top_s.png'},
    ]


def test_page_two_labels_halloween_family_without_enabling_draws():
    entries = page_entries(ROOT, 2)
    assert entries[5]['info']['name'] == 'VR World Halloween Party — Kirito/Asuna/Sinon Rate-Up'
    assert entries[7]['info']['name'] == 'VR World Halloween Party — Silica/Lisbeth/Yuuki Rate-Up'
    assert entries[9]['info']['name'] == 'VR World Halloween Party — All Halloween Characters'
    assert entries[5]['price_list'][0]['price'] == 0
    assert entries[7]['price_list'][0]['price'] == 0
    assert entries[9]['price_list'][0]['price'] == 0


def test_page_two_manifest_keeps_halloween_art_identity():
    manifest = page_manifest(ROOT, 2)
    expected = [
        {'clientId': 600017, 'sourceTargetId': 20041, 'artFile': '20041_scout_top.png'},
        {'clientId': 600018, 'sourceTargetId': 20041, 'artFile': '20041_scout_top_s.png'},
        {'clientId': 600019, 'sourceTargetId': 20042, 'artFile': '20042_scout_top.png'},
        {'clientId': 600020, 'sourceTargetId': 20042, 'artFile': '20042_scout_top_s.png'},
        {'clientId': 600021, 'sourceTargetId': 20043, 'artFile': '20043_scout_top.png'},
        {'clientId': 600022, 'sourceTargetId': 20043, 'artFile': '20043_scout_top_s.png'},
    ]
    assert [row for row in manifest if 20041 <= row['sourceTargetId'] <= 20043] == expected


def test_page_twenty_two_contains_promised_sword_step_up_pilot_identity():
    entries = page_entries(ROOT, 22)
    manifest = page_manifest(ROOT, 22)
    assert entries[1]['info']['id'] == 600253
    assert entries[1]['info']['name'] == 'Promised Sword — 6★ Step-Up Mechanics Pilot'
    row = next(x for x in manifest if x['clientId'] == 600253)
    assert row == {
        'clientId': 600253,
        'sourceTargetId': 21181,
        'artFile': '21181_scout_top_s.png',
    }
    assert entries[1]['price_list'][0]['price'] == 0


def test_full_live_gallery_contains_one_entry_per_source_and_step_up_pilot():
    entries = all_entries(ROOT)
    manifest = all_manifest(ROOT)
    assert len(entries) == len(manifest)
    assert len({row['sourceTargetId'] for row in manifest}) == len(manifest)
    promised = next(row for row in manifest if row['sourceTargetId'] == 21181)
    assert promised['artFile'] == '21181_scout_top_s.png'
    assert entries[promised['clientId'] - 600000]['info']['name'] == 'Promised Sword — 6★ Step-Up Mechanics Pilot'
