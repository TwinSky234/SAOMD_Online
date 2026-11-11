#!/usr/bin/env python3
"""Publish a staged iOS event or ranking pack with its original public banner."""
import argparse
import hashlib
from pathlib import Path
import re
import zipfile

import psycopg
from psycopg.rows import dict_row

from push_automatic_scouts import db_url


def publish(conn, pack_id, revision, ipa_path, dry_run):
    pack = conn.execute("""
        select kind, original_content_id, status, dependencies_verified
        from saomd.ios_content_packs where id = %s and revision = %s for update
    """, (pack_id, revision)).fetchone()
    if (not pack or pack["kind"] not in ("event", "ranking")
            or pack["status"] not in ("draft", "published")
            or not pack["dependencies_verified"]):
        raise ValueError("Stage a verified event or ranking pack before publishing.")

    banner = conn.execute("""
        select f.logical_path, f.byte_size, f.sha256
        from saomd.master_records m
        join saomd.ios_content_pack_files f
          on f.pack_id = %s and f.revision = %s
          and f.logical_path = 'en/' || (m.payload->>'banner_image')
        where m.source_name = 'event' and m.collection = 'items' and m.record_key = %s
        order by m.ordinal limit 1
    """, (pack_id, revision, str(pack["original_content_id"]))).fetchone()
    if not banner:
        raise ValueError("The staged pack is missing the original banner from the event master.")

    logical_path = banner["logical_path"]
    filename = logical_path.rsplit("/", 1)[-1]
    if not re.fullmatch(r"[A-Za-z0-9._-]+\.png", filename):
        raise ValueError(f"Unsupported banner filename: {filename}")
    with zipfile.ZipFile(ipa_path) as ipa:
        entry = ipa.getinfo(f"Payload/QAGL.app/{logical_path}")
        if entry.file_size != banner["byte_size"] or entry.file_size > 8 * 1024 * 1024:
            raise ValueError("The original IPA banner size does not match the staged pack.")
        artwork = ipa.read(entry)
    digest = hashlib.sha256(artwork).hexdigest()
    if not artwork.startswith(b"\x89PNG\r\n\x1a\n") or digest != banner["sha256"]:
        raise ValueError("The original IPA banner does not match the staged pack hash.")

    path = f"banner-preview/{filename}"
    existing = conn.execute("""
        insert into saomd.content_assets as a(path, sha256, size_bytes, mime_type, data)
        values (%s, %s, %s, 'image/png', %s)
        on conflict (path) do update set active = true, data = excluded.data
        where a.sha256 = excluded.sha256 and a.size_bytes = excluded.size_bytes
          and a.mime_type = excluded.mime_type
        returning path
    """, (path, digest, len(artwork), artwork)).fetchone()
    if not existing:
        raise ValueError(f"Public artwork path already holds a different file: {path}")
    conn.execute("""
        update saomd.ios_content_packs set status = 'published', enabled = true
        where id = %s and revision = %s
    """, (pack_id, revision))
    conn.execute("set constraints all immediate")
    if dry_run:
        conn.rollback()
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack_id")
    parser.add_argument("revision", type=int)
    parser.add_argument("original_ipa", type=Path)
    parser.add_argument("--dry-run", action="store_true", help="Validate and roll back all writes.")
    args = parser.parse_args()
    dsn = db_url()
    if not dsn:
        parser.error("Set DATABASE_URL or SUPABASE_DB_URL, or configure the repository's .env.local.")
    try:
        with psycopg.connect(dsn, row_factory=dict_row, connect_timeout=15) as conn:
            path = publish(conn, args.pack_id, args.revision, args.original_ipa, args.dry_run)
    except (ValueError, KeyError, OSError, zipfile.BadZipFile) as error:
        parser.exit(1, f"{error}\n")
    action = "Verified and rolled back" if args.dry_run else "Published"
    print(f"{action} {args.pack_id} revision {args.revision} with {path}")


if __name__ == "__main__":
    main()
