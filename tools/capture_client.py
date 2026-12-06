"""Capture bounded, credential-free scout diagnostics from a USB Frida test device."""
import argparse
import getpass
import hashlib
import json
import threading
import time
from pathlib import Path

PACKAGE = 'com.bandainamcoent.saomdeu'
TEXT_SHA256 = '1028e0a87d64ab64ee1c2156e7fbcec93972e65ed653513ad661d82a67a4e9cc'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=Path('client-capture.jsonl'))
    parser.add_argument('--art-page', type=int, help='Browse installed original character art, 12 images per page in artwork preview only; ignored in live-scout')
    parser.add_argument('--banner-art-preview', action='store_true', help='Three archived banner pictures; draws disabled')
    parser.add_argument('--live-scout', action='store_true', help='Real backend draws triggered by in-game Scout buttons')
    parser.add_argument('--journal-file', type=Path, default=Path('scout-live-journal.sqlite'))
    parser.add_argument('--device-profile', default='bluestacks-test-5575')
    parser.add_argument('--scout-result-preview', action='store_true', help='Local result-screen fixture; no backend draw')
    parser.add_argument('--scout-preview', action='store_true', help='Experimental local Scout list preview; no backend draws')
    parser.add_argument('--native-codec-test', action='store_true', help='Test native JSON conversion on temporary objects after fingerprint verification')
    parser.add_argument('--quest-progress-probe', action='store_true', help='P4.34 read-only quest/release probe; no Scout or backend writes')
    parser.add_argument('--seconds', type=int, default=180)
    parser.add_argument('--stop-file', type=Path, help='Create this file from another terminal to end capture')
    parser.add_argument('--remote', help='Frida endpoint after ADB forwarding, e.g. 127.0.0.1:27042')
    parser.add_argument('--token-file', type=Path, help='Private Gadget authentication token file')
    parser.add_argument('--gadget', action='store_true', help='Attach to a waiting diagnostic Gadget and resume it')
    parser.add_argument('--spawn', action='store_true', help='Start a new test-app process; otherwise attach to the running game')
    args = parser.parse_args()
    if args.art_page is not None and not (args.banner_art_preview or args.live_scout):
        parser.error('--art-page requires --banner-art-preview or --live-scout')
    if args.banner_art_preview and (args.live_scout or args.scout_result_preview):
        parser.error('Banner artwork preview cannot be combined with draw modes')
    if args.banner_art_preview:
        args.scout_preview = True
    if args.live_scout and args.scout_result_preview:
        parser.error('Live Scout and fixed result preview are mutually exclusive')
    if args.scout_result_preview or args.live_scout:
        args.scout_preview = True
    if args.quest_progress_probe and (args.scout_preview or args.scout_result_preview or args.live_scout or args.banner_art_preview or args.native_codec_test):
        parser.error('--quest-progress-probe cannot be combined with Scout/art/native-codec modes')
    live = None
    if args.live_scout:
        from tools.live_scout_backend import LiveScoutBackend
        backend_token = getpass.getpass('Private BACKEND player token (hidden; not Gadget token): ').strip()
        live = LiveScoutBackend(backend_token, args.journal_file, args.device_profile)
    if not 10 <= args.seconds <= 1800:
        parser.error('--seconds must be between 10 and 1800')
    if args.gadget and (not args.remote or not args.token_file or args.spawn):
        parser.error('--gadget requires --remote and --token-file, and cannot use --spawn')
    if args.token_file and not args.remote:
        parser.error('--token-file requires --remote')
    if args.stop_file and args.stop_file.exists():
        parser.error('--stop-file already exists; choose a new path')
    try:
        import frida
    except ImportError:
        parser.error('Install frida in your local analysis environment; a compatible Frida-enabled Android test device is required.')
    manager = frida.get_device_manager()
    options = {}
    if args.token_file:
        token = args.token_file.read_text(encoding='utf-8').strip()
        if not token:
            parser.error('Empty Gadget token file')
        options['token'] = token

    def open_device():
        if args.remote:
            return manager.add_remote_device(args.remote, **options)
        return frida.get_usb_device(timeout=10)

    device = open_device()
    target = 'Gadget' if args.gadget else PACKAGE

    # listen/on_load=wait Gadget can need a short moment after Android creates
    # the process before Frida enumeration is usable. A single early enumerate
    # may close the transport even though the fresh process is healthy.
    # Retry only the read-only Gadget attach bootstrap; never respawn or mutate.
    deadline = time.monotonic() + (12.0 if args.gadget else 0.0)
    last_error = None
    while True:
        try:
            pid = device.spawn([PACKAGE]) if args.spawn else device.get_process(target).pid
            break
        except (frida.TransportError, frida.ProcessNotFoundError) as error:
            last_error = error
            if not args.gadget or time.monotonic() >= deadline:
                if isinstance(error, frida.TransportError):
                    raise RuntimeError(
                        'Gadget connection did not become stable within the bounded '
                        'startup window. Keep SAOMD freshly launched at its startup '
                        'wait screen and rerun the helper.'
                    ) from error
                raise RuntimeError(
                    'Gadget process did not appear within the bounded startup window. '
                    'Keep SAOMD freshly launched at its startup wait screen and rerun '
                    'the helper.'
                ) from error
            time.sleep(0.35)
            if args.remote:
                try:
                    manager.remove_remote_device(args.remote)
                except Exception:
                    pass
                try:
                    device = open_device()
                except frida.TransportError as reconnect_error:
                    last_error = reconnect_error
                    time.sleep(0.35)
    session = None
    done = threading.Event()
    detach_reason = []
    try:
        session = device.attach(pid)
        def detached(reason, *_):
            detach_reason.append(str(reason))
            done.set()
        session.on('detached', detached)
        client = Path(__file__).resolve().parents[1] / 'client'
        if args.quest_progress_probe:
            source = (client / 'p434_quest_progress_probe.js').read_text(encoding='utf-8')
        else:
            source = (client / 'scout_probe.js').read_text(encoding='utf-8')
        if args.native_codec_test or args.scout_preview:
            source = (client / 'native_codec.js').read_text(encoding='utf-8') + '\n' + source
        if args.scout_preview:
            source = '\n'.join((client / name).read_text(encoding='utf-8') for name in (
                'native_player_state.js', 'native_scout_result.js', 'native_lottery.js', 'scout_preview.js')) + '\n' + source
        if args.scout_result_preview:
            source = '\n'.join((client / name).read_text(encoding='utf-8') for name in (
                'scout_art_trace.js', 'scout_art_fix.js', 'scout_result_preview.js')) + '\n' + source
        if args.live_scout:
            source = '\n'.join((client / name).read_text(encoding='utf-8') for name in (
                'scout_art_fix.js', 'scout_visual_trace.js', 'scout_live.js')) + '\n' + source
        if args.banner_art_preview or args.live_scout:
            art = (client / 'historical_banner_preview.js').read_text(encoding='utf-8')
            if args.live_scout:
                # Embed recovered identities for matching only. Supabase decides
                # which capabilities are currently released; no local date filter.
                from tools.scout_art_pages import all_entries, all_manifest
                entries, manifest = all_entries(client.parent), all_manifest(client.parent)
                art += '\nglobalThis.SAOMDHistoricalBanners = ' + json.dumps(entries) + ';\n'
                art += 'globalThis.SAOMDHistoricalBannerMeta = ' + json.dumps(manifest) + ';\n'
                art += 'globalThis.SAOMDDreamStageImage = ' + json.dumps(
                    '/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg') + ';\n'
            elif args.art_page is not None:
                from tools.scout_art_pages import page_entries, page_manifest
                art += '\nglobalThis.SAOMDHistoricalBanners = ' + json.dumps(page_entries(client.parent, args.art_page)) + ';\n'
                art += 'globalThis.SAOMDHistoricalBannerMeta = ' + json.dumps(page_manifest(client.parent, args.art_page)) + ';\n'
            source = art + '\n' + source
        script = session.create_script(source)
        count = 0
        with args.output.open('x', encoding='utf-8') as output:
            def message_received(message, data):
                nonlocal count
                if message.get('type') == 'send':
                    event = message.get('payload', {})
                    if event.get('event') == 'scout-live-request':
                        if live is None:
                            raise RuntimeError('Unexpected live request in diagnostic mode')
                        try:
                            result = live.handle(event)
                            script.post({'type': 'scout-live-reply-' + str(event['id']), 'ok': True, 'result': result})
                            event = {'event': 'scout-live-host-complete', 'action': event['action']}
                        except Exception as error:
                            script.post({'type': 'scout-live-reply-' + str(event['id']), 'ok': False})
                            event = {'event': 'scout-live-host-failed', 'action': event['action'], 'errorType': type(error).__name__}
                    if event.get('event') == 'verify-text':
                        accepted = data is not None and hashlib.sha256(data).hexdigest() == TEXT_SHA256
                        script.post({'type': 'text-verdict', 'accepted': accepted})
                        event = {'event': 'text-verification', 'accepted': accepted}
                    if count < 20000:
                        output.write(json.dumps(event) + '\n'); output.flush(); count += 1
                    if str(event.get('event', '')).startswith(('scout-preview-', 'scout-live-', 'scout-art-', 'p434-')) or event.get('event') in ('native-scout-result-test','native-banner-test','native-codec-test','probe-ready','fingerprint-rejected','hook-installation-failed','unsupported-architecture'):
                        if event.get('event') == 'scout-preview-player-state':
                            print({key: value for key, value in event.items() if key != 'characters'})
                        else:
                            print(event)
                elif message.get('type') == 'error':
                    output.write(json.dumps({'event': 'script-error', 'description': message.get('description')}) + '\n'); output.flush()
            script.on('message', message_received)
            script.load()
            if args.spawn or args.gadget:
                device.resume(pid)
            if args.live_scout:
                print('LIVE SCOUT: open Scout and wait for scout-live-connected. Dream Stage is permanent; Supabase release windows control historical/fallback banners. Reopen Scout to refresh schedule changes. No live paging. Keep the journal file for retries.')
            elif args.scout_result_preview:
                print('RESULT PREVIEW: open Scout, then press the single Scout button once. Local existing-character fixture; no backend draw.')
            elif args.scout_preview:
                print('PREVIEW: once Town loads, tap Scout once. Draws/details are disabled; this does not test a backend draw.')
            print(f'Capture ends automatically after {args.seconds} seconds. Stay on the Town screen if Scout is locked; no Scout interaction is required.')
            if args.quest_progress_probe:
                print('No function replacement, backend call, save write, quest unlock, Mission unlock, Scout action, or wallet action is performed by this probe.')
            elif not args.scout_preview:
                print('Observation only: this does not unlock Scout or submit draws. Ctrl-C ends capture.')
            if args.stop_file:
                print(f'To stop from another terminal, create this file: {args.stop_file.resolve()}')
            deadline = time.monotonic() + args.seconds
            while not done.wait(min(0.5, max(0, deadline - time.monotonic()))):
                if time.monotonic() >= deadline or (args.stop_file and args.stop_file.exists()):
                    break
            if detach_reason:
                output.write(json.dumps({'event': 'device-detached', 'reason': detach_reason[0]}) + '\n')
                output.flush()
    except KeyboardInterrupt:
        pass
    finally:
        if session is not None:
            try:
                session.detach()
            except frida.InvalidOperationError:
                pass
        if args.spawn or args.gadget:
            try:
                device.resume(pid)
            except (frida.TransportError, frida.InvalidOperationError):
                pass
    print(f'Capture saved to {args.output}')


if __name__ == '__main__':
    main()
