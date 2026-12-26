"""
Minimal, file-backed stand-in for the subset of the Firestore client API used by
this app. It lets the backend run fully offline (no firebase_key.json needed).

Supported surface:
    db.collection(name).add(dict)                -> (timestamp, DocRef)
    db.collection(name).document(id)             -> DocRef
    db.collection(name).stream()                 -> iterator[DocSnapshot]
    db.collection(name).where(field, op, value)  -> Query (.stream())
    DocRef.get() / .set(dict) / .update(dict) / .delete() / .id
    DocSnapshot.exists / .id / .to_dict() / .reference
"""

import json
import threading
import time
from contextlib import contextmanager
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

_OPS = {
    "==": lambda a, b: a == b,
    "!=": lambda a, b: a != b,
    "<": lambda a, b: a is not None and a < b,
    "<=": lambda a, b: a is not None and a <= b,
    ">": lambda a, b: a is not None and a > b,
    ">=": lambda a, b: a is not None and a >= b,
    "in": lambda a, b: a in b,
}


class LocalStore:
    def __init__(self, path: Path):
        self._path = Path(path)
        self._lock = threading.RLock()
        self._data: dict[str, dict[str, dict]] = {}
        self._batching = False
        if self._path.exists():
            try:
                self._data = json.loads(self._path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError):
                self._data = {}

    # -- internal helpers -------------------------------------------------
    def _flush(self) -> None:
        if self._batching:
            return
        self._path.parent.mkdir(parents=True, exist_ok=True)
        payload = json.dumps(self._data, indent=2, default=str)
        tmp = self._path.with_suffix(".tmp")
        # Sync clients (OneDrive, Dropbox) and antivirus can briefly lock the file
        # on Windows, so retry the atomic rename before falling back to a direct write.
        for attempt in range(5):
            try:
                tmp.write_text(payload, encoding="utf-8")
                tmp.replace(self._path)
                return
            except PermissionError:
                time.sleep(0.05 * (attempt + 1))
        self._path.write_text(payload, encoding="utf-8")
        tmp.unlink(missing_ok=True)

    @contextmanager
    def batch(self):
        """Group many writes into a single flush."""
        with self._lock:
            self._batching = True
            try:
                yield self
            finally:
                self._batching = False
                self._flush()

    def _col(self, name: str) -> dict[str, dict]:
        return self._data.setdefault(name, {})

    # -- public API ---------------------------------------------------------
    def collection(self, name: str) -> "LocalCollection":
        return LocalCollection(self, name)

    def is_empty(self) -> bool:
        return not any(self._data.values())


class LocalSnapshot:
    def __init__(self, ref: "LocalDocRef", data: dict | None):
        self.reference = ref
        self.id = ref.id
        self._data = data

    @property
    def exists(self) -> bool:
        return self._data is not None

    def to_dict(self) -> dict | None:
        return json.loads(json.dumps(self._data, default=str)) if self._data is not None else None


class LocalDocRef:
    def __init__(self, store: LocalStore, collection: str, doc_id: str):
        self._store = store
        self._collection = collection
        self.id = doc_id

    def get(self) -> LocalSnapshot:
        with self._store._lock:
            return LocalSnapshot(self, self._store._col(self._collection).get(self.id))

    def set(self, data: dict, merge: bool = False) -> None:
        with self._store._lock:
            col = self._store._col(self._collection)
            if merge and self.id in col:
                col[self.id].update(data)
            else:
                col[self.id] = dict(data)
            self._store._flush()

    def update(self, data: dict) -> None:
        with self._store._lock:
            col = self._store._col(self._collection)
            if self.id not in col:
                raise KeyError(f"No document to update: {self._collection}/{self.id}")
            col[self.id].update(data)
            self._store._flush()

    def delete(self) -> None:
        with self._store._lock:
            self._store._col(self._collection).pop(self.id, None)
            self._store._flush()


class LocalQuery:
    def __init__(self, store: LocalStore, collection: str, filters: list[tuple[str, str, Any]]):
        self._store = store
        self._collection = collection
        self._filters = filters

    def where(self, field: str, op: str, value: Any) -> "LocalQuery":
        return LocalQuery(self._store, self._collection, self._filters + [(field, op, value)])

    def stream(self) -> Iterator[LocalSnapshot]:
        with self._store._lock:
            items = list(self._store._col(self._collection).items())
        for doc_id, data in items:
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
