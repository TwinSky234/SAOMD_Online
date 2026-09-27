"""Reproducible helper overlay; explicit allowlist excludes tokens and journals."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
FILES = [
    'tools/scout_release_schedule.py', 'catalog/scout_release_schedule.json',
    'assets/dream_stage_default.jpg', 'docs/SCOUT_RELEASE_SCHEDULE.md',
    'catalog/historical_research/alo_reborn_variants.json',
    'catalog/historical_research/refreshing_wind_variants.json',
    'catalog/historical_research/start_dash_variants.json',
    'catalog/historical_research/vr_halloween_party_variants.json',
    'tools/__init__.py', 'tools/Connect-BridgeProbe.ps1', 'tools/capture_client.py',
    'tools/live_scout_backend.py', 'tools/scout_draw_journal.py',
    'tools/check_scout_backend.py', 'tools/prepare_client555_result.py',
    'tools/reconcile_character_ids.py', 'tools/scout_art_pages.py',
    'backend/client555.py', 'catalog/extracted_art_index.json', 'docs/STEP_UP_V331.md',
    'client/client555_roster.json', 'client/native_codec.js', 'client/native_lottery.js',
    'client/native_player_state.js', 'client/native_scout_result.js', 'client/scout_probe.js',
    'client/scout_preview.js', 'client/scout_live.js', 'client/scout_art_fix.js',
    'client/scout_visual_trace.js', 'client/historical_banner_preview.js',
    'client/scout_art_trace.js', 'client/scout_result_preview.js',
]

def build():
    output = ROOT / 'downloads/SAOMD-Live-Scout-v3.4.1-Dream-Stage-UTF8.zip'
    payloads = {name: (ROOT / name).read_bytes() for name in FILES}
    output.parent.mkdir(exist_ok=True)
    with ZipFile(output, 'w', compression=ZIP_DEFLATED) as archive:
        for name, data in sorted(payloads.items()):
            info = ZipInfo(name, (2026, 9, 27, 0, 0, 0))
            info.compress_type = ZIP_DEFLATED
            archive.writestr(info, data)
    with ZipFile(output) as archive:
        assert archive.testzip() is None
        assert set(archive.namelist()) == set(FILES)
        for name, data in payloads.items():
            assert archive.read(name) == data
    return output

if __name__ == '__main__':
    print(build())
