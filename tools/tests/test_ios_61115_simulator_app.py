import importlib.util
import json
import os
from pathlib import Path
import plistlib
import stat
import struct
import tempfile
import unittest
from zipfile import ZipFile, ZipInfo


SCRIPT = Path(__file__).resolve().parents[1] / "ios_61115_simulator_app.py"
SPEC = importlib.util.spec_from_file_location("ios_61115_simulator_app", SCRIPT)
helper = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(helper)

APP_NAME = "QAGL.app"
APP_PREFIX = "Payload/" + APP_NAME
BODY_OFFSET = 512
MINIMUM = 15 << 16
SDK = 18 << 16


def segment(name, vm, vm_size, file_offset, file_size, sections=()):
    payload = b"".join(sections)
    return struct.pack(
        "<II16s4Q4I", helper.LC_SEGMENT_64, 72 + len(payload), name,
        vm, vm_size, file_offset, file_size, 7, 5, len(sections), 0,
    ) + payload


def mach_image(kind=helper.MH_EXECUTE, platform=helper.PLATFORM_IOS, legacy=True):
    payload = b"Frida-code-and-data" + bytes(109)
    section = struct.pack(
        "<16s16s2Q8I", b"__text", b"__TEXT", BODY_OFFSET, len(payload),
        BODY_OFFSET, 4, 0, 0, 0x80000400, 0, 0, 0,
    )
    text = segment(b"__TEXT", 0, 4096, 0, BODY_OFFSET + len(payload), (section,))
    linkedit = segment(b"__LINKEDIT", 4096, 4096, BODY_OFFSET + len(payload), 16)
    version = (
        struct.pack("<4I", helper.LC_VERSION_MIN_IPHONEOS, 16, MINIMUM, SDK) if legacy
        else struct.pack("<6I", helper.LC_BUILD_VERSION, 24, platform, MINIMUM, SDK, 0)
    )
    name = b"@executable_path/Frameworks/SaomdBridge.dylib\0"
    name += bytes((-len(name)) % 8)
    load = struct.pack("<6I", 0xC if kind == helper.MH_EXECUTE else 0xD, 24 + len(name), 24, 0, 0, 0) + name
    commands = [text, linkedit, version, load]
    if kind == helper.MH_EXECUTE:
        commands.append(struct.pack("<IIQQ", helper.LC_MAIN, 24, BODY_OFFSET, 0))
    table = b"".join(commands)
    header = struct.pack("<8I", 0xFEEDFACF, helper.CPU_TYPE_ARM64, 0, kind, len(commands), len(table), 0, 0)
    data = header + table
    return data + bytes(BODY_OFFSET - len(data)) + payload + b"test-link-edit!!"


def write_ipa(path, executable=None, extras=()):
    info = {
        "CFBundleVersion": helper.BUILD, "CFBundleDisplayName": helper.DISPLAY_NAME,
        "CFBundleIdentifier": "org.saomd.revival.private.startup3",
        "CFBundleExecutable": "QAGL", "CFBundleSupportedPlatforms": ["iPhoneOS"],
        "DTPlatformName": "iphoneos", "DTSDKName": "iphoneos14.4",
        "MinimumOSVersion": helper.MINIMUM_OS_VERSION, "SAOMDExternalResources": True,
        "FeatureConfiguration": {"RestoreScout": True},
    }
    with ZipFile(path, "w") as output:
        output.writestr(APP_PREFIX + "/Info.plist", plistlib.dumps(info))
        output.writestr(APP_PREFIX + "/QAGL", executable if executable is not None else mach_image())
        output.writestr(
            APP_PREFIX + "/Frameworks/SaomdBridge.dylib",
            mach_image(helper.MH_DYLIB, helper.PLATFORM_IOSSIMULATOR, legacy=False),
        )
        output.writestr(APP_PREFIX + "/Resources/ordinary.txt", b"ordinary resources")
        output.writestr(APP_PREFIX + "/embedded.mobileprovision", b"stale profile")
        output.writestr(APP_PREFIX + "/_CodeSignature/CodeResources", b"stale code resources")
        for entry, data in extras:
            output.writestr(entry, data)


def simulate_vtool_and_sign(path):
    """Test load-command mutations without claiming a real or valid signature."""
    data = bytearray(path.read_bytes())
    before = helper.mach_record(data, path.name)
    require_unsigned = before["signature"] is None
    if not require_unsigned:
        raise AssertionError("Test fixtures must begin unsigned")
    offset = 32
    commands = []
    for _ in range(struct.unpack_from("<I", data, 16)[0]):
        kind, size = struct.unpack_from("<II", data, offset)
        command = bytearray(data[offset:offset + size])
        offset += size
        if kind in {helper.LC_VERSION_MIN_IPHONEOS, helper.LC_BUILD_VERSION}:
            command = struct.pack("<6I", helper.LC_BUILD_VERSION, 24, helper.PLATFORM_IOSSIMULATOR, MINIMUM, SDK, 0)
        commands.append(command)

    code_signature = b"\xfa\xde\x0c\xc0" + bytes(12)
    pad = (-len(data)) % 16
    signature_offset = len(data) + pad
    commands.append(struct.pack("<4I", helper.LC_CODE_SIGNATURE, 16, signature_offset, len(code_signature)))
    for command in commands:
        if struct.unpack_from("<I", command)[0] == helper.LC_SEGMENT_64 and command[8:18].startswith(b"__LINKEDIT"):
            fileoff = struct.unpack_from("<Q", command, 40)[0]
            size = signature_offset + len(code_signature) - fileoff
            struct.pack_into("<Q", command, 48, size)
            struct.pack_into("<Q", command, 32, (size + 4095) & ~4095)
    region = b"".join(commands)
    struct.pack_into("<II", data, 16, len(commands), len(region))
    stop = before["body_start"]
    data[32:stop] = region + bytes(stop - 32 - len(region))
    data.extend(bytes(pad))
    data.extend(code_signature)
    path.write_bytes(data)


def change_first_dependency(path):
    data = bytearray(path.read_bytes())
    offset = 32
    for _ in range(struct.unpack_from("<I", data, 16)[0]):
        command, size = struct.unpack_from("<II", data, offset)
        if command & 0x7FFFFFFF == 0xC:
            start = offset + struct.unpack_from("<I", data, offset + 8)[0]
            data[start + 1] = ord("X")
            path.write_bytes(data)
            return
        offset += size
    raise AssertionError("No dylib dependency in test executable")


class SimulatorAppTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.ipa = self.root / "device.ipa"
        self.output = self.root / "prepared"

    def prepared(self):
        write_ipa(self.ipa)
        helper.prepare(self.ipa, self.output)
        return self.output / helper.MANIFEST_NAME, self.output / APP_NAME

    def retarget(self, app):
        simulate_vtool_and_sign(app / "QAGL")
        simulate_vtool_and_sign(app / "Frameworks/SaomdBridge.dylib")

    def test_prepares_exclusive_copy_preserving_identity_and_features(self):
        write_ipa(self.ipa)
        before = helper.file_digest(self.ipa)
        helper.prepare(self.ipa, self.output)
        manifest = json.loads((self.output / helper.MANIFEST_NAME).read_text())
        app = Path(manifest["app_path"])
        self.assertFalse((app / "embedded.mobileprovision").exists())
        self.assertFalse((app / "_CodeSignature").exists())
        info = plistlib.loads((app / "Info.plist").read_bytes())
        self.assertEqual(info["CFBundleIdentifier"], "org.saomd.revival.private.startup3")
        self.assertEqual(info["CFBundleSupportedPlatforms"], ["iPhoneSimulator"])
        self.assertEqual(info["DTPlatformName"], "iphonesimulator")
        self.assertEqual(info["CFBundleVersion"], "61115")
        self.assertTrue(info["SAOMDExternalResources"])
        self.assertEqual(info["FeatureConfiguration"], {"RestoreScout": True})
        images = {image["path"]: image for image in manifest["native_images"]}
        self.assertTrue(images["QAGL"]["needs_conversion"])
        self.assertFalse(images["Frameworks/SaomdBridge.dylib"]["needs_conversion"])
        self.assertEqual(helper.file_digest(self.ipa), before)
        self.assertIs(manifest["runtime_verified"], False)

    def test_verifies_retargeted_images_and_synthetic_signature_growth(self):
        manifest, app = self.prepared()
        self.retarget(app)
        (app / "_CodeSignature").mkdir()
        (app / "_CodeSignature/CodeResources").write_bytes(b"test metadata")
        result = helper.verify(manifest)
        self.assertEqual(result["native_images_verified"], 2)
        self.assertIs(result["runtime_verified"], False)

    def test_rejects_unconverted_device_executable(self):
        manifest, _ = self.prepared()
        with self.assertRaisesRegex(helper.InvalidApp, "missing LC_BUILD_VERSION for iOS Simulator"):
            helper.verify(manifest)

    def test_rejects_mutated_native_section_and_dependency(self):
        manifest, app = self.prepared()
        self.retarget(app)
        executable = app / "QAGL"
        correct = executable.read_bytes()
        modified = bytearray(correct)
        modified[BODY_OFFSET + 3] ^= 1
        executable.write_bytes(modified)
        with self.assertRaisesRegex(helper.InvalidApp, "changed sections"):
            helper.verify(manifest)
        executable.write_bytes(correct)
        change_first_dependency(executable)
        with self.assertRaisesRegex(helper.InvalidApp, "changed commands"):
            helper.verify(manifest)

    def test_rejects_modified_input_ipa(self):
        manifest, app = self.prepared()
        self.retarget(app)
        with self.ipa.open("ab") as stream:
            stream.write(b"changed")
        with self.assertRaisesRegex(helper.InvalidApp, "original IPA has changed"):
            helper.verify(manifest)

    def test_rejects_traversal_case_conflict_and_symbolic_link_before_copy(self):
        symlink = ZipInfo(APP_PREFIX + "/symbolic")
        symlink.create_system = 3
        symlink.external_attr = (stat.S_IFLNK | 0o777) << 16
        cases = [
            (APP_PREFIX + "/../escape", b"no"),
            (APP_PREFIX + "/resources/extra.txt", b"case collision"),
            (symlink, b"../../outside"),
        ]
        for item, data in cases:
            with self.subTest(item=item):
                write_ipa(self.ipa, extras=((item, data),))
                with self.assertRaises(helper.InvalidApp):
                    helper.prepare(self.ipa, self.output)
                self.assertFalse(self.output.exists())

    def test_rejects_unexpected_platform(self):
        write_ipa(self.ipa, executable=mach_image(platform=1, legacy=False))
        with self.assertRaisesRegex(helper.InvalidApp, "unsupported platform 1"):
            helper.prepare(self.ipa, self.output)

    def test_refuses_existing_output_directory(self):
        write_ipa(self.ipa)
        self.output.mkdir()
        existing = self.output / "existing"
        existing.write_bytes(b"keep")
        with self.assertRaises(FileExistsError):
            helper.prepare(self.ipa, self.output)
        self.assertEqual(list(self.output.iterdir()), [existing])
        self.assertEqual(existing.read_bytes(), b"keep")

    @unittest.skipUnless(os.environ.get("SAOMD_REAL_TEST_IPA"), "set SAOMD_REAL_TEST_IPA to check a released IPA")
    def test_released_ipa_prepares_and_verifies_simulated_conversion(self):
        ipa = Path(os.environ["SAOMD_REAL_TEST_IPA"])
        before = helper.file_digest(ipa)
        helper.prepare(ipa, self.output)
        manifest = self.output / helper.MANIFEST_NAME
        app = Path(json.loads(manifest.read_text())["app_path"])
        self.retarget(app)
        result = helper.verify(manifest)
        self.assertEqual(result["native_images_verified"], 2)
        self.assertEqual(helper.file_digest(ipa), before)
        self.assertIs(result["runtime_verified"], False)


if __name__ == "__main__":
    unittest.main()
