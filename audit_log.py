"""Append-only, hash-chained audit log for Veronica's decisions (JSON Lines).

Use:
    log = AuditLog("veronica_audit.jsonl", on_warning=show_to_tony)
    authorize = log.wrap(cedar_authorize)          # use this for EVERY Cedar call
    gate = ReplacementGate(authorize, on_event=log.event)

If a record cannot be written:
  - Veronica's physical actions are refused;
  - everything else (Tony's orders, tracking, the emergency check) keeps Cedar's answer, with a warning.

Each record holds the hash of the one before it, so editing or removing a record in the middle is
detected. Removing records from the END is detected only if you keep `last_hash` somewhere else and
pass it to verify().
"""
import hashlib
import json
import os
import threading
from datetime import datetime, timezone

PHYSICAL_AUTONOMOUS = frozenset({
    "launch_containment_cage", "remove_damaged_part", "launch_spare_part", "install_spare_part",
})
GENESIS = "0" * 64


def _canonical(record):
    return json.dumps(record, sort_keys=True, separators=(",", ":"), default=str)


def _hash(record):
    return hashlib.sha256(_canonical(record).encode("utf-8")).hexdigest()


def verify(path, expected_last_hash=None):
    """Return (record_count, last_hash). Raise ValueError if the chain is broken."""
    count, last = 0, GENESIS
    if os.path.exists(path):
        with open(path, "rb") as f:
            for number, line in enumerate(f, 1):
                try:
                    if not line.endswith(b"\n"):
                        raise ValueError("incomplete line")
                    record = json.loads(line)
                    stored = record.pop("hash")
                    ok = record["seq"] == number and record["prev_hash"] == last and _hash(record) == stored
                except (ValueError, KeyError, TypeError, AttributeError):
                    ok = False
                if not ok:
                    raise ValueError(f"audit log broken at line {number}")
                count, last = number, stored
    if expected_last_hash is not None and last != expected_last_hash:
        raise ValueError("audit log does not end at the expected hash (records removed or added)")
    return count, last


class AuditLog:
    def __init__(self, path, on_warning=print):
        self.path = path
        self._warn = on_warning
        self._lock = threading.Lock()
        self._broken = None
        try:
            self._count, self.last_hash = verify(path)
        except (OSError, ValueError) as e:  # never block Tony: start in the failed state instead
            self._count, self.last_hash = 0, GENESIS
            self._broken = str(e)
            self._warning(f"audit log unusable: {e}")

    def _warning(self, message):
        try:
            self._warn(message)
        except Exception:  # a failing warning channel must not change any decision
            pass

    def write(self, data):
        """Append one record. Return True only if it reached the disk."""
        with self._lock:
            if self._broken:
                return False
            try:
                record = dict(data, seq=self._count + 1, prev_hash=self.last_hash,
                              time=datetime.now(timezone.utc).isoformat())
                record = json.loads(_canonical(record))  # hash exactly what will be read back
                digest = _hash(record)
                line = (_canonical(dict(record, hash=digest)) + "\n").encode("utf-8")
                with open(self.path, "ab", buffering=0) as f:
                    size = f.seek(0, os.SEEK_END)
                    try:
                        if f.write(line) != len(line):
                            raise OSError("partial write")
                        os.fsync(f.fileno())
                    except OSError:
                        try:
                            f.truncate(size)  # do not leave half a record behind
                        except OSError as e:
                            self._broken = f"could not remove a half-written record: {e}"
                        raise
            except Exception as e:
                self._warning(f"audit write failed: {e}")
                return False
            self._count += 1
            self.last_hash = digest
            return True

    def event(self, kind, details):
        """Record something that is not a Cedar decision (gate on/off). Never raises."""
        self.write({"type": "event", "event": kind, "details": details})

    def wrap(self, authorize):
        def audited(principal, action, resource_type, resource_id, context):
            entry = {"type": "decision", "principal": principal, "action": action,
                     "resource_type": resource_type, "resource_id": resource_id, "context": context}
            try:
                allowed, ids = authorize(principal, action, resource_type, resource_id, context)
                ids = list(ids)
            except Exception as e:
                self.write(dict(entry, allowed=False, error=f"{type(e).__name__}: {e}"))
                raise
            written = self.write(dict(entry, allowed=allowed is True, policy_ids=ids))
            if not written and action in PHYSICAL_AUTONOMOUS:
                return False, ["audit.log_write_failed"]
            return allowed, ids

        return audited
