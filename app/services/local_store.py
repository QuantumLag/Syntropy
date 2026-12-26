"""
Documents in a SQLite file, behind the subset of the Firestore client API this app
uses, so the same code runs with or without Firebase.

Supported surface:
    db.collection(name).add(dict)                -> (timestamp, DocRef)
    db.collection(name).document(id)             -> DocRef
    db.collection(name).stream()                 -> iterator[DocSnapshot]
    db.collection(name).where(field, op, value)  -> Query (.stream())
    DocRef.get() / .set(dict) / .update(dict) / .delete() / .id
    DocSnapshot.exists / .id / .to_dict() / .reference
"""

import json
import logging
import sqlite3
import threading
import time
import uuid
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

logger = logging.getLogger(__name__)

_OPS = {
    "==": lambda a, b: a == b,
    "!=": lambda a, b: a != b,
    "<": lambda a, b: a is not None and a < b,
    "<=": lambda a, b: a is not None and a <= b,
    ">": lambda a, b: a is not None and a > b,
    ">=": lambda a, b: a is not None and a >= b,
    "in": lambda a, b: a in b,
}


class DamagedDatabase(RuntimeError):
    pass


class LocalStore:
    def __init__(self, path: Path, legacy_json: Path | None = None):
        self._path = Path(path)
        self._path.parent.mkdir(parents=True, exist_ok=True)
        self._lock = threading.RLock()
        self._depth = 0
        is_new = not self._path.exists()
        self._db = sqlite3.connect(self._path, check_same_thread=False, isolation_level=None, timeout=15)
        try:
            # One file at rest (no -wal beside it), because the folder may be synced or copied.
            self._db.execute("PRAGMA journal_mode=DELETE")
            self._db.execute("PRAGMA synchronous=FULL")
            ok = self._db.execute("PRAGMA quick_check").fetchone()[0] == "ok"
        except sqlite3.DatabaseError:
            ok = False
        if not ok:
            # Starting empty would hide the problem and lose track of real data.
            self._db.close()
            raise DamagedDatabase(
                f"{self._path} is damaged. Restore a backup with: python -m app.manage restore <file>")
        self._db.execute(
            "CREATE TABLE IF NOT EXISTS docs (col TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL,"
            " PRIMARY KEY (col, id)) WITHOUT ROWID")
        if is_new and legacy_json and legacy_json.exists():
            self._import_json(legacy_json)

    def _import_json(self, path: Path) -> None:
        """Bring over data from versions that kept everything in one JSON file."""
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except ValueError:
            aside = path.with_suffix(f".unreadable-{int(time.time())}.json")
            path.replace(aside)
            logger.error("%s is damaged. Moved to %s; starting empty.", path, aside)
            return
        with self.batch():
            for col, docs in data.items():
                for doc_id, doc in docs.items():
                    self._put(col, doc_id, doc)
        path.replace(path.with_suffix(".imported.json"))
        logger.info("Moved data from %s to %s", path.name, self._path.name)

    # -- internal helpers -------------------------------------------------
    def _read(self, col: str, doc_id: str) -> dict | None:
        with self._lock:
            row = self._db.execute("SELECT body FROM docs WHERE col=? AND id=?", (col, doc_id)).fetchone()
        return json.loads(row[0]) if row else None

    def _put(self, col: str, doc_id: str, data: dict) -> None:
        self._db.execute("INSERT OR REPLACE INTO docs VALUES (?,?,?)",
                         (col, doc_id, json.dumps(data, default=str, ensure_ascii=False)))

    @contextmanager
    def batch(self):
        """All of the writes inside happen, or none of them do."""
        with self._lock:
            if self._depth == 0:
                self._db.execute("BEGIN IMMEDIATE")
            self._depth += 1
            try:
                yield self
            except BaseException:
                self._depth -= 1
                if self._depth == 0:
                    self._db.execute("ROLLBACK")
                raise
            self._depth -= 1
            if self._depth == 0:
                self._db.execute("COMMIT")

    # -- public API ---------------------------------------------------------
    def collection(self, name: str) -> "LocalCollection":
        return LocalCollection(self, name)

    def is_empty(self) -> bool:
        with self._lock:
            return self._db.execute("SELECT 1 FROM docs LIMIT 1").fetchone() is None

    def backup_to(self, path: Path) -> None:
        """A consistent copy, safe to take while the app is in use."""
        with self._lock:
            copy = sqlite3.connect(path)
            try:
                self._db.backup(copy)
            finally:
                copy.close()

    def close(self) -> None:
        with self._lock:
            self._db.close()


class LocalSnapshot:
    def __init__(self, ref: "LocalDocRef", data: dict | None):
        self.reference = ref
        self.id = ref.id
        self._data = data

    @property
    def exists(self) -> bool:
        return self._data is not None

    def to_dict(self) -> dict | None:
        return self._data


class LocalDocRef:
    def __init__(self, store: LocalStore, collection: str, doc_id: str):
        self._store = store
        self._collection = collection
        self.id = doc_id

    def get(self) -> LocalSnapshot:
        return LocalSnapshot(self, self._store._read(self._collection, self.id))

    def set(self, data: dict, merge: bool = False) -> None:
        with self._store.batch():
            old = (self._store._read(self._collection, self.id) or {}) if merge else {}
            self._store._put(self._collection, self.id, {**old, **data})

    def update(self, data: dict) -> None:
        with self._store.batch():
            old = self._store._read(self._collection, self.id)
            if old is None:
                raise KeyError(f"No document to update: {self._collection}/{self.id}")
            self._store._put(self._collection, self.id, {**old, **data})

    def delete(self) -> None:
        with self._store.batch():
            self._store._db.execute("DELETE FROM docs WHERE col=? AND id=?", (self._collection, self.id))


class LocalQuery:
    def __init__(self, store: LocalStore, collection: str, filters: list[tuple[str, str, Any]]):
        self._store = store
        self._collection = collection
        self._filters = filters

    def where(self, field: str, op: str, value: Any) -> "LocalQuery":
        return LocalQuery(self._store, self._collection, self._filters + [(field, op, value)])

    def stream(self) -> Iterator[LocalSnapshot]:
        with self._store._lock:
            rows = self._store._db.execute(
                "SELECT id, body FROM docs WHERE col=? ORDER BY id", (self._collection,)).fetchall()
        for doc_id, body in rows:
            data = json.loads(body)
            if all(_OPS[op](data.get(f), v) for f, op, v in self._filters):
                yield LocalSnapshot(LocalDocRef(self._store, self._collection, doc_id), data)


class LocalCollection(LocalQuery):
    def __init__(self, store: LocalStore, name: str):
        super().__init__(store, name, [])

    def document(self, doc_id: str | None = None) -> LocalDocRef:
        return LocalDocRef(self._store, self._collection, doc_id or uuid.uuid4().hex[:20])

    def add(self, data: dict):
        ref = self.document()
        ref.set(data)
        return datetime.now(timezone.utc), ref
