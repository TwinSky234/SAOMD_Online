#!/usr/bin/env python3
"""Push the automatically generated Scout contracts straight into the configured Supabase/Postgres backend.

This is intentionally a database writer. Credentials come only from DATABASE_URL
or SUPABASE_DB_URL in the local environment; no database secret is stored in Git.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

import psycopg
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parents[1]


def load_contracts(directory: Path):
    out = []
    for path in sorted(directory.glob("*.json")):
        raw = json.loads(path.read_text(encoding="utf-8"))
        if raw.get("provenance") != "personal_standard_fallback":
            raise ValueError(f"{path}: unsupported provenance")
        if raw.get("mode") not in ("normal", "step_up"):
            raise ValueError(f"{path}: unsupported mode")
        out.append((path, raw))
    return out


def _dotenv_value(path: Path, names):
    if not path.exists():
        return None
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        if key.strip() not in names:
            continue
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"'):
            value = value[1:-1]
        return value
    return None


def db_url(explicit=None):
    return (
        explicit
        or os.environ.get("DATABASE_URL")
        or os.environ.get("SUPABASE_DB_URL")
        or _dotenv_value(ROOT/".env.local", {"DATABASE_URL","SUPABASE_DB_URL"})
    )


def main(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--contracts", type=Path, default=ROOT/"generated"/"automatic_scout_contracts")
    p.add_argument("--database-url", default=None, help="Optional override. Prefer DATABASE_URL/SUPABASE_DB_URL env vars.")
    p.add_argument("--report", type=Path, default=ROOT/"generated"/"automatic_scout_database_push.json")
    args = p.parse_args(argv)

    dsn = db_url(args.database_url)
    if not dsn:
        print("ERROR: Set DATABASE_URL/SUPABASE_DB_URL, or save it in the git-ignored .env.local file.", file=sys.stderr)
        return 2

    contracts = load_contracts(args.contracts)
    if not contracts:
        print(f"ERROR: no automatic Scout contracts found in {args.contracts}", file=sys.stderr)
        return 2

    applied = []
    with psycopg.connect(dsn, row_factory=dict_row, prepare_threshold=None, connect_timeout=15) as conn:
        conn.execute("SET statement_timeout='120s'")
        conn.execute("SET lock_timeout='15s'")
        with conn.transaction():
            # Fail early if this backend has not received the fallback schema migration.
            allowed = conn.execute("""
                select pg_get_constraintdef(oid) as definition
                from pg_constraint
                where conrelid='saomd.banners'::regclass
                  and conname='banners_provenance_check'
            """).fetchone()
            if not allowed or "personal_standard_fallback" not in allowed["definition"]:
                raise RuntimeError("Backend schema is not ready for personal_standard_fallback banners")

            # Read all existing historical identities once. Doing one query per
            # banner made hosted population unnecessarily slow across the Supabase
            # session pooler.
            existing_rows = conn.execute("""
                select id, provenance, historical_source_id, historical_art_file
                from saomd.banners
                where historical_source_id is not null
                  and historical_art_file is not null
            """).fetchall()
            by_identity = {
                (int(row["historical_source_id"]), row["historical_art_file"]): row
                for row in existing_rows
            }

            accepted = []
            stale_ids = set()
            for path, c in contracts:
                bid = c["id"]
                sid = int(c["source_target_id"])
                art = c["art_file"]
                conflict = by_identity.get((sid, art))
                if conflict and conflict["id"] != bid:
                    if conflict["provenance"] == "historical_verified":
                        applied.append({
                            "id": bid, "source_target_id": sid, "art_file": art,
                            "status": "skipped_historical_verified",
                            "existing_id": conflict["id"],
                        })
                        continue
                    if conflict["provenance"] == "personal_standard_fallback":
                        # Preserve the existing banner primary key when a Scout
                        # changes classification (e.g. normal -> Step-Up).
                        # Draw history references banners.id, so deleting or
                        # replacing that row would violate the draws FK.
                        c = dict(c)
                        c["id"] = conflict["id"]
                    else:
                        raise RuntimeError(
                            f"{sid}/{art}: identity already belongs to "
                            f"{conflict['id']} ({conflict['provenance']})"
                        )

                pool = c.get("pool") or []
                if not pool:
                    raise ValueError(f"{path}: empty pool")
                accepted.append((path, c, pool))

            target_ids = [c["id"] for _, c, _ in accepted]

            # The completed draft is now the activation gate. Do not delete
            # old banners: draw history has a foreign key to banners.id.
            # Instead deactivate personal fallback rows that are no longer
            # generated. Historical-verified rows are untouched.
            obsolete_ids = {
                row["id"] for row in existing_rows
                if row["provenance"] == "personal_standard_fallback"
                and row["id"] not in target_ids
            }
            if obsolete_ids:
                conn.execute(
                    "update saomd.banners set active=false where id = any(%s)",
                    (sorted(obsolete_ids),)
                )

            # stale_ids is retained only for compatibility with older code
            # paths; classification changes now preserve the existing PK.
            if stale_ids:
                conn.execute(
                    "update saomd.banners set active=false where id = any(%s)",
                    (sorted(stale_ids),)
                )
            if target_ids:
                conn.execute("delete from saomd.banner_pool where banner_id = any(%s)", (target_ids,))

            banner_rows = []
            for _, c, _ in accepted:
                draw = c.get("draw_options")
                step = c.get("step_rules")
                banner_rows.append((
                    c["id"], c["name"], int(c["cost"]),
                    "Automatic personal standard Scout; not a historical verification.",
                    None if step is None else json.dumps(step, separators=(",",":")),
                    "personal_standard_fallback", int(c["source_target_id"]), c["art_file"],
                    None if draw is None else json.dumps(draw, separators=(",",":")),
                ))

            if banner_rows:
                with conn.cursor() as cur:
                    cur.executemany("""
                        insert into saomd.banners(
                            id,name,cost,active,rules_note,step_rules,provenance,
                            historical_source_id,historical_art_file,draw_options
                        ) values (%s,%s,%s,true,%s,%s::jsonb,%s,%s,%s,%s::jsonb)
                        on conflict(id) do update set
                            name=excluded.name,
                            cost=excluded.cost,
                            active=true,
                            rules_note=excluded.rules_note,
                            step_rules=excluded.step_rules,
                            provenance=excluded.provenance,
                            historical_source_id=excluded.historical_source_id,
                            historical_art_file=excluded.historical_art_file,
                            draw_options=excluded.draw_options
                    """, banner_rows)

            # Pool population is the large part (hundreds of thousands of rows).
            # COPY keeps this to a streaming PostgreSQL operation instead of one
            # INSERT round trip per character per banner.
            expected_counts = {}
            with conn.cursor() as cur:
                with cur.copy(
                    "COPY saomd.banner_pool (banner_id, character_id, weight) FROM STDIN"
                ) as copy:
                    for _, c, pool in accepted:
                        bid = c["id"]
                        expected_counts[bid] = len(pool)
                        for row in pool:
                            copy.write_row((bid, int(row["character_id"]), int(row["weight"])))

            actual_counts = {}
            if target_ids:
                rows = conn.execute("""
                    select banner_id, count(*) as n
                    from saomd.banner_pool
                    where banner_id = any(%s)
                    group by banner_id
                """, (target_ids,)).fetchall()
                actual_counts = {row["banner_id"]: int(row["n"]) for row in rows}

            for path, c, pool in accepted:
                bid = c["id"]
                if actual_counts.get(bid) != expected_counts[bid]:
                    raise RuntimeError(
                        f"{bid}: pool verification failed "
                        f"({actual_counts.get(bid)} != {expected_counts[bid]})"
                    )
                applied.append({
                    "id": bid,
                    "source_target_id": int(c["source_target_id"]),
                    "art_file": c["art_file"],
                    "mode": c["mode"],
                    "free": bool(c.get("free")),
                    "status": "saved_to_database",
                    "pool_rows": len(pool),
                })

    args.report.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "schema_version": 1,
        "database_write": True,
        "contracts_seen": len(contracts),
        "saved_to_database": sum(x["status"]=="saved_to_database" for x in applied),
        "skipped_historical_verified": sum(x["status"]=="skipped_historical_verified" for x in applied),
        "entries": applied,
    }
    args.report.write_text(json.dumps(payload, indent=2)+"\n", encoding="utf-8")
    print(json.dumps({k:v for k,v in payload.items() if k!="entries"}, indent=2))
    print(f"Report: {args.report}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
