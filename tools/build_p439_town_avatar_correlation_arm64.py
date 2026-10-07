"""P4.39 build-only read-only Town avatar correlation probe on installed P4.38 ARM64."""
import argparse, hashlib, json, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIB = "lib/arm64-v8a/libcocos2dcpp.so"
BOOT = "lib/arm64-v8a/libsaomd_boot.js.so"
PROBE = ROOT / "client" / "p439_town_avatar_correlation.js"

P433_LIBCOCOS_SHA = "2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958"
P438_MARKER = b"/* === SAOMD P4.38 READ-ONLY TOWN FAMILY PROBE BEGIN === */"
BEGIN = b"\n\n/* === SAOMD P4.39 READ-ONLY TOWN AVATAR CORRELATION BEGIN === */\n"
END = b"\n/* === SAOMD P4.39 READ-ONLY TOWN AVATAR CORRELATION END === */\n"

def sha(data):
    return hashlib.sha256(data).hexdigest()

def is_signature(name):
    upper = name.upper()
    return name.startswith("META-INF/") and (
        upper == "META-INF/MANIFEST.MF"
        or upper.endswith((".SF", ".RSA", ".DSA", ".EC"))
    )

def load(path):
    with zipfile.ZipFile(path) as z:
        infos = z.infolist()
        names = [i.filename for i in infos]
        if len(names) != len(set(names)):
            raise ValueError("Duplicate ZIP members")
        if names.count(BOOT) != 1 or names.count(LIB) != 1:
            raise ValueError("Unexpected ARM64 layout")
        return infos, {i.filename: z.read(i) for i in infos}

def probe_bytes():
    data = PROBE.read_bytes()
    text = data.decode("utf-8")
    required = (
        "SAOMD_TOWN_P439",
        "readOnly:true",
        "town-avatar-correlation",
        "20960340",
        "20960940",
        "20972328",
    )
    for item in required:
        if item not in text:
            raise ValueError("Probe contract missing " + item)
    forbidden = ("Memory.write", "writeU", "Interceptor.replace", "retval.replace")
    for item in forbidden:
        if item in text:
            raise ValueError("Forbidden write primitive " + item)
    return data

def expected_boot(source_boot):
    if P438_MARKER not in source_boot:
        raise ValueError("Source is not installed P4.38 lineage")
    if BEGIN in source_boot or END in source_boot:
        raise ValueError("P4.39 probe already present")
    return source_boot + BEGIN + probe_bytes() + END

def verify(source, candidate):
    _, old = load(source)
    _, new = load(candidate)

    if sha(old[LIB]) != P433_LIBCOCOS_SHA:
        raise ValueError("Installed libcocos SHA mismatch")
    if new[LIB] != old[LIB]:
        raise ValueError("libcocos changed")

    expected = expected_boot(old[BOOT])
    if new[BOOT] != expected:
        raise ValueError("Candidate boot is not exact P4.38 + P4.39")

    for name, value in old.items():
        if is_signature(name) or name == BOOT:
            continue
        if name not in new or new[name] != value:
            raise ValueError("Non-boot payload changed: " + name)

    return {
        "scope": "p439-read-only-town-avatar-correlation",
        "sourceArm64Sha256": sha(Path(source).read_bytes()),
        "sourceBootSha256": sha(old[BOOT]),
        "probeSha256": sha(probe_bytes()),
        "patchedBootSha256": sha(expected),
        "candidateSha256": sha(Path(candidate).read_bytes()),
        "changedPayloadMembers": [BOOT],
        "libcocosChanged": False,
        "readOnly": True,
    }

def build(source, output):
    output = Path(output)
    if output.exists():
        raise ValueError("Output exists")
    infos, data = load(source)
    patched = expected_boot(data[BOOT])

    with zipfile.ZipFile(source) as zin, zipfile.ZipFile(output, "x") as zout:
        for info in infos:
            if is_signature(info.filename):
                continue
            zout.writestr(info, patched if info.filename == BOOT else zin.read(info))
    return verify(source, output)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-arm64", required=True)
    parser.add_argument("--output-unsigned")
    parser.add_argument("--verify-candidate")
    parser.add_argument("--report")
    args = parser.parse_args()

    if bool(args.output_unsigned) == bool(args.verify_candidate):
        parser.error("Specify exactly one of --output-unsigned or --verify-candidate")

    result = (
        build(args.source_arm64, args.output_unsigned)
        if args.output_unsigned
        else verify(args.source_arm64, args.verify_candidate)
    )

    if args.report:
        Path(args.report).write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))
