"""Verify the checked-in source and app inputs for the 61115 Mac build."""

from hashlib import file_digest
import json
from pathlib import Path


def verify_files(root, entries):
    for name, record in entries.items():
        path = root / name
        path.resolve().relative_to(root.resolve())
        expected = record["sha256"] if isinstance(record, dict) else record
        with path.open("rb") as stream:
            actual = file_digest(stream, "sha256").hexdigest()
        if actual != expected:
            raise ValueError(f"SHA-256 mismatch for {path}")
        if isinstance(record, dict) and path.stat().st_size != record["bytes"]:
            raise ValueError(f"Size mismatch for {path}")


def main():
    root = Path(__file__).resolve().parents[1]
    inputs = root / "ios/release-inputs/61115"
    reference = root / "ios/release-reference/61115"
    manifest = json.loads((inputs / "manifest.json").read_text(encoding="utf-8"))
    if manifest["build"] != 61115 or manifest["baseline_build"] != 61114:
        raise ValueError("Unexpected release input manifest")
    verify_files(inputs, manifest["input_files"])
    verify_files(reference, manifest["compiler_source"])
    print("Verified 61115 compiler source and packaging input hashes.")


if __name__ == "__main__":
    main()
