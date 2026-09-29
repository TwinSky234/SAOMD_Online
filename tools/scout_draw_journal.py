"""Durable host-side draw intent and response journal; no network or native calls."""
import json
import sqlite3
import uuid
from contextlib import contextmanager


class DrawJournal:
    def __init__(self, path):
        self.db = sqlite3.connect(path, timeout=10, isolation_level=None, check_same_thread=False)
        self.db.execute('PRAGMA synchronous=FULL')
        self.db.execute('''CREATE TABLE IF NOT EXISTS intents (
            id TEXT PRIMARY KEY, account TEXT NOT NULL, device TEXT NOT NULL,
            banner TEXT NOT NULL, count INTEGER NOT NULL, response TEXT,
            prepared TEXT, acknowledged INTEGER NOT NULL DEFAULT 0)''')
        columns={row[1] for row in self.db.execute('PRAGMA table_info(intents)')}
        if 'request' not in columns:
            self.db.execute('ALTER TABLE intents ADD COLUMN request TEXT')
        self.db.execute('''CREATE UNIQUE INDEX IF NOT EXISTS one_pending_draw
            ON intents(account,device) WHERE acknowledged=0''')

    @contextmanager
    def transaction(self):
        self.db.execute('BEGIN IMMEDIATE')
        try:
            yield
            self.db.execute('COMMIT')
        except BaseException:
            self.db.execute('ROLLBACK')
            raise

    def begin(self, account, device, banner, count, request=None):
        if any(not isinstance(v, str) or not v for v in (account, device, banner)):
            raise ValueError('Account, device and banner are required')
        if type(count) is not int or count not in (1, 11):
            raise ValueError('Only one or eleven draws are supported')
        if request is not None and type(request) is not dict:
            raise ValueError('Draw request context must be an object')
        encoded = None if request is None else json.dumps(
            request, sort_keys=True, separators=(',', ':'), allow_nan=False)
        with self.transaction():
            old = self.db.execute(
                'SELECT id,banner,count,request FROM intents WHERE account=? AND device=? AND acknowledged=0',
                (account, device)).fetchone()
            if old:
                if old[1:3] != (banner, count):
                    raise ValueError('Resolve the pending draw before starting a different request')
                if old[3] is None and encoded is not None:
                    # Legacy journals predate request-context persistence. Step-Up
                    # did not exist there, so attaching the first validated context
                    # is safe and makes future restarts deterministic.
                    self.db.execute('UPDATE intents SET request=? WHERE id=?', (encoded, old[0]))
                return old[0]
            key = 'scout_' + uuid.uuid4().hex
            self.db.execute(
                'INSERT INTO intents(id,account,device,banner,count,request) VALUES(?,?,?,?,?,?)',
                (key, account, device, banner, count, encoded))
            return key

    def pending(self, account, device):
        """Read an existing charged/uncertain intent WITHOUT making a new key.

        Used when an administrator remotely disables native charged draws
        after a draw was already confirmed. The old same-key reconciliation
        MUST remain possible, but no fresh debit may start during the pause.
        """
        row=self.db.execute(
            'SELECT id FROM intents WHERE account=? AND device=? AND acknowledged=0',
            (account, device)).fetchone()
        return self.read(row[0], account, device) if row else None

    def read(self, key, account, device):
        row = self.db.execute(
            'SELECT banner,count,request,response,prepared,acknowledged FROM intents WHERE id=? AND account=? AND device=?',
            (key, account, device)).fetchone()
        if row is None:
            raise ValueError('Draw is not owned by this account/device')
        return dict(request_key=key, banner_id=row[0], count=row[1],
                    request=json.loads(row[2]) if row[2] is not None else None,
                    response=json.loads(row[3]) if row[3] is not None else None,
                    prepared=json.loads(row[4]) if row[4] is not None else None,
                    acknowledged=bool(row[5]))

    def record(self, key, account, device, field, value):
        if field not in ('response', 'prepared') or type(value) is not dict:
            raise ValueError('Expected a response or prepared-result object')
        encoded = json.dumps(value, sort_keys=True, separators=(',', ':'), allow_nan=False)
        with self.transaction():
            row = self.read(key, account, device)
            if row[field] is not None:
                if json.dumps(row[field], sort_keys=True, separators=(',', ':'), allow_nan=False) != encoded:
                    raise ValueError('A saved draw result cannot be replaced')
                return
            if row['acknowledged'] or (field == 'prepared' and row['response'] is None):
                raise ValueError('Invalid draw journal transition')
            self.db.execute(f'UPDATE intents SET {field}=? WHERE id=?', (encoded, key))

    def acknowledge(self, key, account, device):
        with self.transaction():
            row = self.read(key, account, device)
            if row['prepared'] is None:
                raise ValueError('Persist the prepared response before acknowledging delivery')
            self.db.execute('UPDATE intents SET acknowledged=1 WHERE id=?', (key,))

    def close(self):
        self.db.close()
