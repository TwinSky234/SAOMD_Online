"""Read-only hosted Scout preflight. Never submits draws or modifies the APK."""
import argparse
import getpass
import json
import sys
from pathlib import Path
from urllib.request import Request, build_opener, HTTPRedirectHandler
from urllib.error import HTTPError, URLError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tools.reconcile_character_ids import plan

BASE = 'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api'
ACCOUNT = 'b4c61b70-677d-4369-87b6-7e3557849530'
BANNER = 'personal-all-4plus'

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def read_capture(path):
    captures = []
    with open(path, encoding='utf-8-sig') as stream:
        for line in stream:
            event = json.loads(line)
            if event.get('event') == 'scout-preview-player-state':
                captures.append(event)
    if len(captures) != 1:
        raise ValueError('Expected exactly one runtime player-state event')
    capture = captures[0]
    if (capture.get('version') != 1 or capture.get('build') != 555
            or capture.get('complete') is not True
            or capture.get('scope') != 'client-character-identities-and-levels'
            or not isinstance(capture.get('characters'), list)
            or not capture['characters'] or capture.get('count') != len(capture['characters'])):
        raise ValueError('Incomplete or unsupported runtime capture')
    return capture


def check(capture, snapshot, banners, rates):
    if snapshot.get('player', {}).get('id') != ACCOUNT:
        raise ValueError('The token belongs to a different backend account')
    mapping = plan(capture['characters'], snapshot)
    banner = next((b for b in banners if b.get('id') == BANNER and b.get('active') is True), None)
    if banner is None or type(banner.get('cost')) is not int or banner['cost'] != 25:
        raise ValueError('Expected active personal banner at 25 diamonds per pull')
    if rates.get('banner_id') != BANNER or not rates.get('items'):
        raise ValueError('Missing banner pool')
    local = {row['master_character_id'] for row in capture['characters']}
    unsupported = sorted({row['character_id'] for row in rates['items']} - local)
    return dict(event='scout-backend-preflight', authenticated=True,
                backendDiamonds=snapshot['player']['diamonds'],
                serverOwnedCharacters=len(snapshot['inventory']),
                localCharacters=len(local), poolCharacters=len(rates['items']),
                unverifiedLocalMasters=unsupported, mappedCharacters=len(mapping['bindings']),
                singleCost=25, elevenCost=275, drawsSubmitted=0,
                liveClientDrawsEnabled=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--capture', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.output.exists():
            raise ValueError('Output already exists; choose a new filename')
        capture = read_capture(args.capture)
        token = getpass.getpass('Private BACKEND player token (not Gadget token; input hidden): ').strip()
        if not 32 <= len(token) <= 256 or any(ord(c) < 33 or ord(c) > 126 for c in token):
            raise ValueError('Invalid backend token format')
        opener = build_opener(NoRedirect())
        def get(path):
            request = Request(BASE + path, headers={'Authorization': 'Bearer ' + token}, method='GET')
            with opener.open(request, timeout=20) as response:
                data = response.read(4 * 1024 * 1024 + 1)
                if len(data) > 4 * 1024 * 1024:
                    raise ValueError('Backend response exceeds expected size')
                return json.loads(data)
        result = check(capture, get('/v1/player-state'), get('/v1/banners'), get('/v1/banners/' + BANNER + '/rates'))
        with args.output.open('x', encoding='utf-8') as stream:
            json.dump(result, stream, indent=2)
        print(json.dumps(result, indent=2))
        print('Saved report:', args.output)
    except HTTPError as error:
        parser.exit(1, f'Backend returned HTTP {error.code}. No draw submitted.\n')
    except URLError:
        parser.exit(1, 'Cannot reach backend. No draw submitted.\n')
    except (ValueError, OSError, KeyError, TypeError) as error:
        parser.exit(1, f'Preflight failed ({type(error).__name__}). Check the input file and account token. No draw submitted.\n')

if __name__ == '__main__':
    main()
