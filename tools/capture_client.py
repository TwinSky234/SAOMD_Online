"""Capture bounded, credential-free scout diagnostics from a USB Frida test device."""
import argparse
import hashlib
import json
import threading
from pathlib import Path

PACKAGE = 'com.bandainamcoent.saomdeu'
TEXT_SHA256 = '1028e0a87d64ab64ee1c2156e7fbcec93972e65ed653513ad661d82a67a4e9cc'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=Path('client-capture.jsonl'))
    parser.add_argument('--seconds', type=int, default=180)
    parser.add_argument('--spawn', action='store_true', help='Start a new test-app process; otherwise attach to the running game')
    args = parser.parse_args()
    if not 10 <= args.seconds <= 1800:
        parser.error('--seconds must be between 10 and 1800')
    try:
        import frida
    except ImportError:
        parser.error('Install frida in your local analysis environment; a compatible Frida-enabled Android test device is required.')
    device = frida.get_usb_device(timeout=10)
    pid = device.spawn([PACKAGE]) if args.spawn else device.get_process(PACKAGE).pid
    session = None
    done = threading.Event()
    try:
        session = device.attach(pid)
        session.on('detached', lambda *_: done.set())
        source = (Path(__file__).resolve().parents[1] / 'client/scout_probe.js').read_text()
        script = session.create_script(source)
        count = 0
        with args.output.open('x', encoding='utf-8') as output:
            def message_received(message, data):
                nonlocal count
                if message.get('type') == 'send':
                    event = message.get('payload', {})
                    if event.get('event') == 'verify-text':
                        accepted = data is not None and hashlib.sha256(data).hexdigest() == TEXT_SHA256
                        script.post({'type': 'text-verdict', 'accepted': accepted})
                        event = {'event': 'text-verification', 'accepted': accepted}
                    if count < 20000:
                        output.write(json.dumps(event) + '\n'); output.flush(); count += 1
                    if event.get('event') in ('probe-ready','fingerprint-rejected','hook-installation-failed','unsupported-architecture'):
                        print(event)
                elif message.get('type') == 'error':
                    output.write(json.dumps({'event': 'script-error', 'description': message.get('description')}) + '\n'); output.flush()
            script.on('message', message_received)
            script.load()
            if args.spawn:
                device.resume(pid)
            print('Open Scout, then Ranking if available. The probe does not unlock screens, redirect traffic or submit draws. Ctrl-C ends capture.')
            done.wait(args.seconds)
    except KeyboardInterrupt:
        pass
    finally:
        if session is not None:
            try:
                session.detach()
            except frida.InvalidOperationError:
                pass
        if args.spawn:
            try:
                device.resume(pid)
            except frida.Error:
                pass
    print(f'Capture saved to {args.output}')


if __name__ == '__main__':
    main()
