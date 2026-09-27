"""Personal rotation windows, independent of historical pools and mode contracts."""
import json
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_PATH = Path(__file__).resolve().parents[1] / 'catalog/scout_release_schedule.json'


def timestamp(value):
    if not isinstance(value, str):
        raise ValueError('Schedule dates must be ISO 8601 strings with a timezone')
    date = datetime.fromisoformat(value.replace('Z', '+00:00'))
    if date.tzinfo is None:
        raise ValueError('Schedule dates require an explicit timezone, e.g. +08:00')
    return date.timestamp()


def load_schedule(path=DEFAULT_PATH):
    path = Path(path)
    if not path.exists():
        return {}
    raw = json.loads(path.read_text(encoding='utf-8'))
    if raw.get('version') != 1 or not isinstance(raw.get('banners'), dict):
        raise ValueError('Invalid Scout release schedule')
    windows = {}
    for source, row in raw['banners'].items():
        if not source.isdecimal() or int(source) <= 0 or not isinstance(row, dict):
            raise ValueError('Invalid Scout schedule identity')
        # Both dates are required. Missing dates deliberately disable the row.
        if not row.get('starts_at') or not row.get('ends_at'):
            continue
        start, end = timestamp(row['starts_at']), timestamp(row['ends_at'])
        if not 0 <= start < end <= 2147483647:
            raise ValueError('Scout schedule must have start < end within the client timestamp range')
        windows[int(source)] = (start, end)
    return windows


def is_released(windows, source, now=None):
    now = datetime.now(timezone.utc).timestamp() if now is None else now
    window = windows.get(source)
    return window is not None and window[0] <= now < window[1]


def scheduled_catalogue(entries, manifest, windows):
    """Inject configured identities only; preserve global IDs before filtering."""
    selected = [row for row in manifest if row['sourceTargetId'] in windows]
    ids = {row['clientId'] for row in selected}
    return [row for row in entries if row['info']['id'] in ids], selected
