"""Export committed iOS bridge code for a separate private macOS build host.

No network access, game files, working-tree changes or credentials are included.
Git's Windows autocrlf filter must not turn the exported shell script into CRLF.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile


def export(repo: Path, revision: str, output: Path):
    commit = subprocess.check_output(
        ['git', 'rev-parse', '--verify', revision + '^{commit}'], cwd=repo, text=True).strip()
    archive = output / 'saomd-ios-source.zip'
    manifest = output / 'source-manifest.json'
    if archive.exists() or manifest.exists():
        raise ValueError('Choose a new output directory; existing inputs are retained')
    output.mkdir(parents=True, exist_ok=True)
    subprocess.run(['git', '-c', 'core.autocrlf=false', 'archive', '--format=zip',
                    '--output=' + str(archive.resolve()), commit, 'ios'], cwd=repo, check=True)
    with zipfile.ZipFile(archive) as source:
        assert source.testzip() is None
        for name in source.namelist():
            assert name.startswith('ios/') and '..' not in Path(name).parts
            assert Path(name).suffix.lower() not in {'.ipa', '.apk', '.dylib', '.a', '.o', '.p12', '.mobileprovision'}
        script = source.read('ios/build-bridge.sh')
        assert b'\r' not in script and b'set -euo pipefail\n' in script
    report = dict(schema=1, source_repository='TwinSky234/SAOMD_Online',
                  source_branch='codex/personal-backend', source_commit=commit,
                  archive=archive.name, archive_sha256=hashlib.sha256(archive.read_bytes()).hexdigest(),
                  scope='iOS bridge source and synthetic tests only',
                  game_binaries_included=False, credentials_included=False)
    manifest.write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--revision', default='HEAD')
    parser.add_argument('--out', required=True, type=Path)
    args = parser.parse_args()
    print(json.dumps(export(Path(__file__).resolve().parents[1], args.revision, args.out), indent=2))
