"""Fail CI if the committed asset conversion result unexpectedly changes."""
import json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
expected=json.loads((root/'docs/conversion-report.json').read_text())
actual=json.loads((root/'decoded/manifest.json').read_text())
def fingerprint(report):
    return {r['source']:{k:r.get(k) for k in ['status','sha256','schema_sha256','json_sha256','vectors']} for r in report}
if fingerprint(expected)!=fingerprint(actual):raise SystemExit('Conversion changed: inspect decoded/manifest.json and update the report after verification.')
print('Conversion matches the verified snapshot')
