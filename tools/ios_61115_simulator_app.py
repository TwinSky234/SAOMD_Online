#!/usr/bin/env python3
"""Prepare and check an experimental Simulator bundle without modifying the IPA."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import stat
import struct
import unicodedata
from zipfile import BadZipFile, ZipFile


BUILD = "61115"
DISPLAY_NAME = "SAOMD_Revive"
MINIMUM_OS_VERSION = "15.0"
MINIMUM_OS_NUMBER = 15 << 16
MANIFEST_NAME = "app-manifest.json"

MH_MAGIC_64 = b"\xcf\xfa\xed\xfe"
OTHER_MACH_MAGICS = {
    b"\xfe\xed\xfa\xcf", b"\xce\xfa\xed\xfe", b"\xfe\xed\xfa\xce",
    b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca", b"\xca\xfe\xba\xbf", b"\xbf\xba\xfe\xca",
}
CPU_TYPE_ARM64 = 0x0100000C
MH_EXECUTE, MH_DYLIB, MH_BUNDLE = 2, 6, 8
LC_SEGMENT_64 = 0x19
LC_CODE_SIGNATURE = 0x1D
LC_ENCRYPTION_INFO, LC_ENCRYPTION_INFO_64 = 0x21, 0x2C
LC_VERSION_MIN_IPHONEOS = 0x25
LC_BUILD_VERSION = 0x32
LC_MAIN, LC_UNIXTHREAD = 0x80000028, 0x5
PLATFORM_IOS, PLATFORM_IOSSIMULATOR = 2, 7
DYLIB_COMMANDS = {0xC, 0xD, 0x18, 0x1F, 0x20, 0x23}
ZERO_FILL_TYPES = {0x1, 0xC, 0x12}
OTHER_PLATFORM_COMMANDS = {0x24, 0x2F, 0x30}
PROVISIONING_NAMES = {"embedded.mobileprovision", "embedded.provisionprofile"}
WINDOWS_RESERVED = re.compile(r"^(?:aux|con|nul|prn|com[1-9¹²³]|lpt[1-9¹²³])$", re.I)


class InvalidApp(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise InvalidApp(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def file_digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def safe_parts(name):
    parts = name.removesuffix("/").split("/")
    for part in parts:
        require(
            part not in {"", ".", ".."}
            and not part.endswith((" ", "."))
            and not WINDOWS_RESERVED.fullmatch(part.split(".", 1)[0])
            and not any(ord(c) < 32 or c in '\\:*?"<>|' for c in part),
            f"Unsafe bundle path: {name!r}",
        )
    return tuple(parts)


def zip_entries(archive):
    entries = {}
    known_paths = {}
    roots = set()
    for info in archive.infolist():
        name = info.orig_filename
        require(name == info.filename, f"Invalid ZIP member name: {name!r}")
        parts = safe_parts(name)
        directory = info.is_dir()
        mode = info.external_attr >> 16
        file_type = stat.S_IFMT(mode)
        require(
            file_type in {0, stat.S_IFDIR if directory else stat.S_IFREG},
            f"Unsupported entry type, such as a symbolic link: {name}",
        )
        require(parts not in entries, f"Duplicate ZIP entry: {name}")
        for end in range(1, len(parts) + 1):
            path = parts[:end]
            entity = (path, end < len(parts) or directory)
            key = tuple(unicodedata.normalize("NFC", element).casefold() for element in path)
            require(known_paths.setdefault(key, entity) == entity, f"Conflicting bundle paths: {name}")
        entries[parts] = (info, mode)
        if len(parts) >= 2 and parts[0] == "Payload" and parts[1].endswith(".app"):
            roots.add(parts[:2])
    require(len(roots) == 1, "Expected exactly one app in the IPA Payload.")
    return roots.pop(), entries


def code_metadata(parts):
    return "_codesignature" in {part.casefold() for part in parts} or parts[-1].casefold() == "coderesources"


def manifest_file(path):
    return {"path": str(path), "bytes": path.stat().st_size, "sha256": file_digest(path)}


def c_string(data, offset, minimum, description):
    require(minimum <= offset < len(data), f"Invalid {description} string position.")
    end = data.find(b"\0", offset)
    require(end != -1, f"Unterminated {description}.")
    return data[offset:end].decode("utf-8")


def read_segment(command, image, name):
    require(len(command) >= 72, f"{name}: short segment command.")
    segment_name, vm_address, vm_size, file_offset, file_size, _, _, count, _ = struct.unpack_from(
        "<16s4Q4I", command, 8
    )
    segment_name = segment_name.split(b"\0", 1)[0].decode("ascii", "backslashreplace")
    require(len(command) == 72 + 80 * count, f"{name}: invalid section table size.")
    require(file_offset + file_size <= len(image), f"{name}: segment extends outside the file.")
    sections = []
    for index in range(count):
        start = 72 + 80 * index
        section_name, _, address, size, offset, _, _, _, flags, _, _, _ = struct.unpack_from(
            "<16s16s2Q8I", command, start
        )
        section = {
            "segment": segment_name,
            "name": section_name.split(b"\0", 1)[0].decode("ascii", "backslashreplace"),
            "address": address,
            "size": size,
            "offset": offset,
        }
        if size and flags & 0xFF not in ZERO_FILL_TYPES:
            require(
                offset > 0 and file_offset <= offset <= offset + size <= file_offset + file_size,
                f"{name}: section extends outside its segment.",
            )
            section["sha256"] = digest(image[offset:offset + size])
        sections.append(section)
    return {
        "name": segment_name, "file_offset": file_offset, "file_size": file_size,
        "vm_address": vm_address, "vm_size": vm_size,
    }, sections


def mach_record(image, name):
    require(len(image) >= 32 and image[:4] == MH_MAGIC_64, f"{name}: expected a thin 64-bit Mach-O.")
    _, cpu, subtype, kind, count, command_size, flags, reserved = struct.unpack_from("<8I", image)
    require(cpu == CPU_TYPE_ARM64 and subtype & 0xFFFFFF in {0, 1}, f"{name}: expected an ARM64 image.")
    require(kind in {MH_EXECUTE, MH_DYLIB, MH_BUNDLE}, f"{name}: unsupported Mach-O image type.")
    end = 32 + command_size
    require(0 < count <= command_size // 8 and end <= len(image), f"{name}: invalid command region.")
    offset = 32
    commands, segments, sections, dependencies = [], [], [], []
    platform = signature = entrypoint = linkedit = None
    platform_size = 0
    for _ in range(count):
        require(offset + 8 <= end, f"{name}: truncated load command.")
        kind_code, size = struct.unpack_from("<II", image, offset)
        require(size >= 8 and size % 8 == 0 and offset + size <= end, f"{name}: invalid command size.")
        command = image[offset:offset + size]
        offset += size
        if kind_code in OTHER_PLATFORM_COMMANDS:
            raise InvalidApp(f"{name}: incompatible legacy platform command.")
        if kind_code in {LC_BUILD_VERSION, LC_VERSION_MIN_IPHONEOS}:
            require(platform is None, f"{name}: multiple platform commands.")
            platform_size = size
            if kind_code == LC_BUILD_VERSION:
                require(size >= 24, f"{name}: short platform command.")
                platform_id, min_os, sdk, tool_count = struct.unpack_from("<4I", command, 8)
                require(size == 24 + 8 * tool_count, f"{name}: invalid platform tools table.")
                require(platform_id in {PLATFORM_IOS, PLATFORM_IOSSIMULATOR}, f"{name}: unsupported platform {platform_id}.")
                platform = {"id": platform_id, "min_os": min_os, "sdk": sdk, "legacy": False}
            else:
                require(size == 16, f"{name}: invalid legacy iPhoneOS command.")
                min_os, sdk = struct.unpack_from("<II", command, 8)
                platform = {"id": PLATFORM_IOS, "min_os": min_os, "sdk": sdk, "legacy": True}
            continue
        if kind_code == LC_CODE_SIGNATURE:
            require(signature is None and size == 16, f"{name}: invalid code signature command.")
            start, length = struct.unpack_from("<II", command, 8)
            require(
                start >= end and length > 0 and start + length <= len(image)
                and not any(image[start + length:]),
                f"{name}: code signature is not a valid trailing range.",
            )
            signature = {"offset": start, "size": length}
            continue
        if kind_code == LC_SEGMENT_64:
            segment, segment_sections = read_segment(command, image, name)
            segments.append(segment)
            sections.extend(segment_sections)
            if segment["name"] == "__LINKEDIT":
                require(linkedit is None, f"{name}: multiple __LINKEDIT segments.")
                linkedit = segment
                # The signer can change the size of the trailing signature and its segment.
                command = command[:32] + bytes(8) + command[40:48] + bytes(8) + command[56:]
        if kind_code in {LC_ENCRYPTION_INFO, LC_ENCRYPTION_INFO_64}:
            require(size >= 20 and struct.unpack_from("<I", command, 16)[0] == 0, f"{name}: encrypted image.")
        if kind_code & 0x7FFFFFFF in DYLIB_COMMANDS:
            require(size >= 24, f"{name}: invalid dylib reference.")
            path_offset = struct.unpack_from("<I", command, 8)[0]
            dependencies.append([kind_code, c_string(command, path_offset, 24, "dylib name")])
        if kind_code in {LC_MAIN, LC_UNIXTHREAD}:
            require(entrypoint is None, f"{name}: multiple entry points.")
            require(size >= 24, f"{name}: invalid entry point.")
            entrypoint = [kind_code, *struct.unpack_from("<QQ", command, 8)] if kind_code == LC_MAIN else [kind_code, digest(command)]
        commands.append([kind_code, digest(command)])
    require(offset == end and platform is not None, f"{name}: invalid or missing platform metadata.")
    require(kind != MH_EXECUTE or entrypoint is not None, f"{name}: executable has no entry point.")
    if signature:
        require(
            linkedit is not None
            and linkedit["file_offset"] <= signature["offset"]
            and signature["offset"] + signature["size"] <= linkedit["file_offset"] + linkedit["file_size"],
            f"{name}: signature is outside __LINKEDIT.",
        )

    data_offsets = [segment["file_offset"] for segment in segments if segment["file_size"] and segment["file_offset"]]
    data_offsets.extend(section["offset"] for section in sections if "sha256" in section)
    body_end = signature["offset"] if signature else len(image)
    require(data_offsets and end <= min(data_offsets) <= body_end, f"{name}: invalid payload placement.")
    first_data = min(data_offsets)
    padding = image[end:first_data]
    body_start = end + len(padding) - len(padding.lstrip(b"\0"))
    require(
        all(section["offset"] + section["size"] <= body_end for section in sections if "sha256" in section),
        f"{name}: a section overlaps the signature.",
    )
    return {
        "path": name, "kind": kind, "cpu": cpu, "subtype": subtype, "flags": flags, "reserved": reserved,
        "needs_conversion": platform["id"] == PLATFORM_IOS,
        "platform": platform, "platform_command_size": platform_size, "signature": signature,
        "header_end": end, "body_start": body_start, "body_end": body_end,
        "body_sha256": digest(image[body_start:body_end]), "commands": commands,
        "dependencies": dependencies, "entrypoint": entrypoint,
        "sections": sections, "linkedit": linkedit,
    }


def walk_bundle(app):
    require(app.is_dir() and not app.is_symlink(), "The app bundle is missing or is a symbolic link.")

    def traversal_error(error):
        raise error

    for folder, directories, filenames in os.walk(app, followlinks=False, onerror=traversal_error):
        for name in sorted(directories + filenames):
            path = Path(folder) / name
            relative = path.relative_to(app)
            mode = path.lstat().st_mode
            require(
                stat.S_ISREG(mode) or stat.S_ISDIR(mode),
                f"Unsupported file type in app: {relative.as_posix()}",
            )
            yield relative, path, stat.S_ISDIR(mode)


def app_contents(app):
    native = {}
    resources = {}
    for relative, path, directory in walk_bundle(app):
        require(relative.name.casefold() not in PROVISIONING_NAMES, f"Unexpected provisioning profile: {relative}")
        if directory or code_metadata(relative.parts):
            continue
        name = relative.as_posix()
        with path.open("rb") as stream:
            magic = stream.read(4)
        if magic == MH_MAGIC_64:
            native[name] = mach_record(path.read_bytes(), name)
        else:
            require(magic not in OTHER_MACH_MAGICS and path.suffix != ".dylib", f"{name}: unsupported Mach-O architecture.")
            resources[name] = file_digest(path)
    return native, resources


def require_identity(plist):
    require(plist.get("CFBundleVersion") == BUILD, f"Expected build {BUILD}.")
    require(plist.get("CFBundleDisplayName") == DISPLAY_NAME, f"Expected app name {DISPLAY_NAME}.")
    bundle_id = plist.get("CFBundleIdentifier")
    executable = plist.get("CFBundleExecutable")
    require(isinstance(bundle_id, str) and bundle_id, "App has no bundle identifier.")
    require(isinstance(executable, str) and len(safe_parts(executable)) == 1 and executable != "Info.plist", "Invalid app executable name.")
    require(plist.get("MinimumOSVersion") == MINIMUM_OS_VERSION, f"Expected minimum OS {MINIMUM_OS_VERSION}.")
    return bundle_id, executable


def prepare(ipa, output):
    ipa = ipa.resolve(strict=True)
    original = manifest_file(ipa)
    with ZipFile(ipa) as archive:
        root, entries = zip_entries(archive)
        plist_entry = entries.get(root + ("Info.plist",))
        require(plist_entry is not None and not plist_entry[0].is_dir(), "IPA is missing the app Info.plist.")
        plist = plistlib.loads(archive.read(plist_entry[0]))
        bundle_id, executable = require_identity(plist)
        require(root + (executable,) in entries, "IPA is missing the app executable.")

        output.mkdir(parents=True, exist_ok=False)
        output = output.resolve()
        app = output / root[-1]
        app.mkdir()
        for parts, (info, mode) in entries.items():
            if parts[:2] != root or len(parts) <= 2:
                continue
            relative = parts[2:]
            if code_metadata(relative) or relative[-1].casefold() in PROVISIONING_NAMES:
                continue
            target = app.joinpath(*relative)
            if info.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(info) as reader, target.open("xb") as writer:
                    shutil.copyfileobj(reader, writer)
                permissions = (mode & 0o755) | 0o400
                if relative == (executable,):
                    permissions |= 0o100
                if relative == ("Info.plist",):
                    permissions |= 0o200
                target.chmod(permissions)

    plist["CFBundleSupportedPlatforms"] = ["iPhoneSimulator"]
    plist["DTPlatformName"] = "iphonesimulator"
    sdk = plist.get("DTSDKName", "")
    plist["DTSDKName"] = "iphonesimulator" + sdk.removeprefix("iphoneos") if sdk.startswith("iphoneos") else "iphonesimulator"
    with (app / "Info.plist").open("wb") as stream:
        plistlib.dump(plist, stream, fmt=plistlib.FMT_BINARY)

    images, resources = app_contents(app)
    require(executable in images and images[executable]["kind"] == MH_EXECUTE, "App has no ARM64 main executable.")
    for image in images.values():
        platform_space = max(0, 24 - image["platform_command_size"]) if image["needs_conversion"] else 0
        signature_space = 0 if image["signature"] else 16
        require(
            image["body_start"] - image["header_end"] >= platform_space + signature_space,
            f"{image['path']}: insufficient zero header padding for platform and signature commands.",
        )
    require(manifest_file(ipa) == original, "The input IPA changed during preparation.")
    manifest = {
        "format": 1, "input_ipa": original, "app_path": str(app),
        "executable_path": str(app / executable), "executable_name": executable,
        "minimum_os_version": MINIMUM_OS_VERSION, "bundle_id": bundle_id,
        "build": BUILD, "display_name": DISPLAY_NAME, "runtime_verified": False,
        "native_images": [images[name] for name in sorted(images)], "resources": resources,
    }
    path = output / MANIFEST_NAME
    with path.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(manifest, stream, indent=2)
        stream.write("\n")
    return {
        "manifest_path": str(path), "app_path": str(app), "executable_path": str(app / executable),
        "build": BUILD, "display_name": DISPLAY_NAME, "bundle_id": bundle_id,
        "minimum_os_version": MINIMUM_OS_VERSION, "native_images_prepared": len(images),
        "runtime_verified": False,
    }


def verify_image(path, before, after):
    name = before["path"]
    require(
        after["platform"]["id"] == PLATFORM_IOSSIMULATOR and not after["platform"]["legacy"],
        f"{name}: missing LC_BUILD_VERSION for iOS Simulator.",
    )
    require(after["platform"]["min_os"] == MINIMUM_OS_NUMBER, f"{name}: incorrect Simulator minimum OS.")
    for key in ("kind", "cpu", "subtype", "flags", "reserved", "commands", "dependencies", "entrypoint", "sections"):
        require(before[key] == after[key], f"{name}: changed {key}.")
    if before["linkedit"] != after["linkedit"]:
        require(before["signature"] or after["signature"], f"{name}: unsigned __LINKEDIT layout changed.")
        segment = after["linkedit"]
        require(segment and segment["file_size"] <= segment["vm_size"] <= segment["file_size"] + 16383, f"{name}: unexpected signed __LINKEDIT size.")

    body_start, body_end = before["body_start"], before["body_end"]
    image = path.read_bytes()
    require(
        after["header_end"] <= body_start <= body_end <= after["body_end"]
        and not any(image[after["header_end"]:body_start]),
        f"{name}: changed header/payload boundary.",
    )
    require(digest(image[body_start:body_end]) == before["body_sha256"], f"{name}: native payload changed.")
    require(
        after["body_end"] - body_end <= 15 and not any(image[body_end:after["body_end"]]),
        f"{name}: unexpected bytes outside the original payload and signature.",
    )


def verify(path):
    path = path.resolve(strict=True)
    with path.open(encoding="utf-8") as stream:
        manifest = json.load(stream)
    require(manifest["format"] == 1 and manifest["runtime_verified"] is False, "Unknown or invalid manifest.")
    app = Path(manifest["app_path"])
    require(app.is_absolute() and app.parent == path.parent and app.suffix == ".app", "Manifest app path is outside its output directory.")
    ipa = Path(manifest["input_ipa"]["path"])
    require(manifest_file(ipa) == manifest["input_ipa"], "The original IPA has changed.")
    images, resources = app_contents(app)
    require(resources == manifest["resources"], "App resources or platform plist changed.")
    plist = plistlib.loads((app / "Info.plist").read_bytes())
    bundle_id, executable = require_identity(plist)
    require(bundle_id == manifest["bundle_id"] and executable == manifest["executable_name"], "Bundle identity or executable changed.")
    require(
        plist["CFBundleSupportedPlatforms"] == ["iPhoneSimulator"] and plist["DTPlatformName"] == "iphonesimulator",
        "App Info.plist does not target iOS Simulator.",
    )
    require(Path(manifest["executable_path"]) == app / executable, "Manifest executable path does not match the app.")
    expected = {image["path"]: image for image in manifest["native_images"]}
    require(images.keys() == expected.keys(), "The set of app native images changed.")
    for name, before in expected.items():
        app_path = app.joinpath(*safe_parts(name))
        verify_image(app_path, before, images[name])
    return {
        "manifest_path": str(path), "app_path": str(app), "executable_path": str(app / executable),
        "bundle_id": bundle_id, "build": BUILD, "display_name": DISPLAY_NAME,
        "minimum_os_version": MINIMUM_OS_VERSION,
        "native_images_verified": len(images), "resources_verified": len(resources),
        "runtime_verified": False,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    copy_app = commands.add_parser("prepare", help="Extract an IPA to a fresh directory and record immutable inputs.")
    copy_app.add_argument("--ipa", required=True, type=Path)
    copy_app.add_argument("--output-dir", required=True, type=Path)
    check_app = commands.add_parser("verify", help="Check the prepared app after platform conversion and signing.")
    check_app.add_argument("--manifest", required=True, type=Path)
    args = parser.parse_args()
    try:
        result = prepare(args.ipa, args.output_dir) if args.command == "prepare" else verify(args.manifest)
    except (OSError, ValueError, BadZipFile, plistlib.InvalidFileException, struct.error, KeyError, TypeError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
