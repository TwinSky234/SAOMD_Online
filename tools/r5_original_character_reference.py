#!/usr/bin/env python3
"""Extract one original build555 character catalogue reference, READ ONLY.

Reads EXISTING verified decoded/character.json + converter manifest + exact
repo original character.bin and fb/character.schema. Does NOT interpolate
Level70 to Level1 or claim that catalogue base_value equals battle Level1:
the original native stat getter/level-curve algorithm remains unverified.
Does NOT alter SQL/player inventory/Native roster/saves or contact backend.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys


EXPECTED_MASTER_ID = 11001
STAT_FIELDS = (
    "hp", "mp", "attack", "defense", "critical_chance",
    "mental", "accuracy", "evasion"
)
STAT_KEYS = ("base_value", "max_value", "limit_break_max_value")
MAX_JSON_BYTES = 100 * 1024 * 1024
MAX_ASSET_BYTES = 48 * 1024 * 1024


class OriginalCatalogueStop(ValueError):
    """Do not silently make up native stats or use a changed asset."""


def canonical_schema_sha256(schema: dict) -> str:
    return hashlib.sha256(json.dumps(
        schema, sort_keys=True, separators=(",", ":")
    ).encode("utf-8")).hexdigest()


def decoded_json_sha256(rows: dict) -> str:
    # MUST match tools.decode_assets.convert canonical converter serialization.
    return hashlib.sha256(json.dumps(
        rows, ensure_ascii=False, allow_nan=False, separators=(",", ":")
    ).encode("utf-8")).hexdigest()


def file_sha256(path: Path, limit: int) -> str:
    if not path.is_file() or path.stat().st_size > limit:
        raise OriginalCatalogueStop("original catalogue input missing/oversized: " + path.name)
    digest = hashlib.sha256()
    with path.open("rb") as reader:
        for block in iter(lambda: reader.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def inspect_kirito(
    *,
    decoded: dict,
    manifest: list,
    original_sha256: str,
    schema: dict,
    master_id: int = EXPECTED_MASTER_ID,
) -> dict:
    if not isinstance(decoded, dict) or not isinstance(manifest, list):
        raise OriginalCatalogueStop("converter output or manifest malformed")
    sources = [s for s in manifest
               if isinstance(s, dict) and s.get("source") == "character.bin"]
    if len(sources) != 1 or sources[0].get("status") != "decoded" or (
        sources[0].get("schema") != "character.schema"
    ):
        raise OriginalCatalogueStop("character.bin lacks ONE successful original decode")
    provenance = sources[0]
    if provenance.get("sha256") != original_sha256 or (
        provenance.get("schema_sha256") != canonical_schema_sha256(schema)
    ) or provenance.get("json_sha256") != decoded_json_sha256(decoded):
        raise OriginalCatalogueStop("original binary/schema/decoded JSON hash mismatch")
    source = decoded.get("items")
    if not isinstance(source, list) or not source:
        raise OriginalCatalogueStop("original character catalogue items missing")
    if provenance.get("vectors", {}).get("items") != len(source):
        raise OriginalCatalogueStop("original character vector count mismatch")
    selected = [row for row in source
                if isinstance(row, dict) and row.get("id") == master_id]
    if len(selected) != 1:
        raise OriginalCatalogueStop("expected EXACTLY one original master11001, not DummyDriver local71")
    record = selected[0]
    if record.get("rarity") != 1:
        raise OriginalCatalogueStop("original master11001 is not rarity1 in uploaded data")
    stats = {}
    for field in STAT_FIELDS:
        val = record.get(field)
        if val is None:
            stats[field] = None   # original schema field absent => not invented
            continue
        if not isinstance(val, dict) or set(val) != set(STAT_KEYS) or any(
            not isinstance(val[k], int) or isinstance(val[k], bool) or
            not 0 <= val[k] <= 0xFFFFFFFF for k in STAT_KEYS
        ):
            raise OriginalCatalogueStop("malformed original stat struct " + field)
        stats[field] = {k: val[k] for k in STAT_KEYS}
    if any(stats[f] is None for f in ("hp", "attack", "defense")):
        raise OriginalCatalogueStop("original Kirito HP/ATK/DEF stat struct unavailable")
    names = ("name", "character_name", "sprite_image", "typography")
    description = {name: record.get(name) for name in names}
    if not isinstance(record.get("ability_board_id"), int):
        raise OriginalCatalogueStop("original Kirito ability board missing")
    result = {
        "kind": "r5-original-master11001-catalogue-reference",
        "build": 555,
        "original_character_bin_sha256": original_sha256,
        "original_character_schema_sha256": provenance["schema_sha256"],
        "decoded_character_json_sha256": provenance["json_sha256"],
        "original_character_rows_total": len(source),
        "original_master_id": master_id,
        "original_catalogue_rarity": record["rarity"],
        "descriptions_from_original_asset": description,
        "original_ability_board_id": record["ability_board_id"],
        "original_sword_skill_catalogue_ids": record.get("sword_skills"),
        "original_passive_skill_catalogue_ids": record.get("passive_skills"),
        "original_stat_structs": stats,
        "source_stat_struct_keys": list(STAT_KEYS),
        "source_stat_base_value_is_automatically_playable_level1": False,
        "level1_battle_stat_formula_verified": False,
        "read_level_native_getter_body_verified": False,
        "native_character_plus_0x70_level70_written": False,
        "backend_owner_verified_by_catalogue_data": False,
        "original_game_asset_modified": False,
        "native_save_modified": False,
        "backend_contacted_or_written": False,
        "apk_built_or_installed": False,
    }
    return result


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--asset", type=Path,
                   default=Path("split_InstallTimeAssetPack/assets/character.bin"))
    p.add_argument("--schema", type=Path, default=Path("fb/character.schema"))
    p.add_argument("--decoded", type=Path, default=Path("decoded/character.json"))
    p.add_argument("--manifest", type=Path, default=Path("decoded/manifest.json"))
    p.add_argument("--output-json", required=True, type=Path)
    p.add_argument("--expected-reference", type=Path,
                   help="Optional previous GREEN-CI original source attestation for change detection")
    args = p.parse_args(argv)
    if args.output_json.suffix != ".json" or args.output_json.exists():
        raise OriginalCatalogueStop("output must be a NEW .json file: no overwrite")
    for file in (args.schema, args.decoded, args.manifest):
        if not file.is_file() or file.stat().st_size > MAX_JSON_BYTES:
            raise OriginalCatalogueStop("missing/oversized converter input: " + file.name)
    binary_hash = file_sha256(args.asset, MAX_ASSET_BYTES)
    schema = json.loads(args.schema.read_text(encoding="utf8"))
    decoded = json.loads(args.decoded.read_text(encoding="utf8"))
    manifest = json.loads(args.manifest.read_text(encoding="utf8"))
    result = inspect_kirito(decoded=decoded, manifest=manifest,
                            original_sha256=binary_hash, schema=schema)
    if args.expected_reference is not None:
        if not args.expected_reference.is_file() or (
            args.expected_reference.stat().st_size > MAX_JSON_BYTES
        ):
            raise OriginalCatalogueStop("missing/oversized prior original attestation")
        previous = json.loads(args.expected_reference.read_text(encoding="utf8"))
        if not isinstance(previous, dict):
            raise OriginalCatalogueStop("prior original attestation is not an object")
        # Prior CI link is a documentary field, never part of the asset bytes.
        previous.pop("provenance_github_ci_run", None)
        previous.pop("provenance_verified_decoded_asset_only", None)
        if previous != result:
            raise OriginalCatalogueStop(
                "original character.bin/schema/stat reference drifted from pinned GREEN CI"
            )
    args.output_json.parent.mkdir(parents=True, exist_ok=True)
    with args.output_json.open("x", encoding="utf8") as target:
        json.dump(result, target, indent=2, ensure_ascii=False, allow_nan=False)
        target.write("\n")
    print("R5_ORIGINAL_KIRITO_11001_CATALOGUE=" +
          json.dumps(result, ensure_ascii=False, allow_nan=False, separators=(",", ":")))
    print("PASS: exact original character.bin + schema + decoded JSON hash; NO playable Level1 inference")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OriginalCatalogueStop, OSError, ValueError) as exc:
        print("R5 original character reference STOP: " + str(exc), file=sys.stderr)
        raise SystemExit(2) from exc
