"""Validate the actual executable entry selected by GumJS, not just VFS magic.

Frida 17.2.17 gumquickscriptbackend.c chooses the FIRST asset whose name
ends in '.js'. A '.mjs' application is skipped; a dependency may run instead.
This validator deliberately accepts only our single-package build format.
"""
from pathlib import PurePosixPath
import re

MAGIC = '📦\n'.encode()
SEP = '\n✄\n'.encode()


def validate_frida_entrypoint(data: bytes, expected_basename: str = 'entry.js') -> str:
    if not expected_basename.endswith('.js'):
        raise ValueError('GumJS executable entry must end in .js, not .mjs')
    if not data.startswith(MAGIC) or SEP not in data:
        raise ValueError('missing Frida VFS header')
    header, payload = data[len(MAGIC):].split(SEP, 1)
    assets = []
    names = set()
    for line in header.decode('utf8').splitlines():
        if line.startswith('↻ '):
            if not assets or line[2:] in names:
                raise ValueError('invalid or duplicate module alias')
            names.add(line[2:])
            continue
        match = re.fullmatch(r'([1-9][0-9]*) (/[^\r\n]+)', line)
        if not match or match[2] in names:
            raise ValueError('invalid or duplicate module header')
        names.add(match[2])
        assets.append((match[2], int(match[1])))
    offset = 0
    executable = None
    entry_source = None
    for index, (name, size) in enumerate(assets):
        if index:
            if payload[offset:offset + len(SEP)] != SEP:
                raise ValueError('module byte count or delimiter mismatch')
            offset += len(SEP)
        source = payload[offset:offset + size]
        if len(source) != size:
            raise ValueError('truncated module')
        source.decode('utf8')
        offset += size
        if executable is None and name.endswith('.js'):
            executable, entry_source = name, source
    if offset != len(payload):
        raise ValueError('unexpected trailing bytes or extra package')
    if executable is None or PurePosixPath(executable).name != expected_basename:
        raise ValueError('wrong executable entry selected by GumJS: ' + str(executable))
    if (b'r5-k1-one-original-kirito-boot-source-pilot' not in entry_source or
            b'rpc.exports' not in entry_source):
        raise ValueError('selected entry is not the SAOMD K1 application')
    return executable
