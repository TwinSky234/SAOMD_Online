import os
from contextlib import contextmanager
import psycopg
from psycopg.rows import dict_row

@contextmanager
def connect(url=None):
    dsn=url or os.environ.get('DATABASE_URL')
    if not dsn:
        raise RuntimeError('Set DATABASE_URL to a PostgreSQL database (local or Supabase session pooler).')
    # No persistent prepared statements: compatible with Supabase poolers.
    with psycopg.connect(dsn, row_factory=dict_row, prepare_threshold=None, connect_timeout=10) as conn:
        conn.execute("SET statement_timeout='30s'")
        conn.execute("SET lock_timeout='10s'")
        yield conn
