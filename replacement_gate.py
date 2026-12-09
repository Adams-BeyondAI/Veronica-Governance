"""Sets replacement_authorized for the spare-part flow.

Cedar keeps no state, so the "Tony already approved this replacement" fact has to live
outside it. This gate holds it:

  1. Tony's request_part_replacement goes to Cedar. If Cedar allows it, the gate remembers
     an authorization for that one part.
  2. Veronica's steps (remove_damaged_part, launch_spare_part, install_spare_part) are sent to
     Cedar with replacement_authorized filled in BY THE GATE. Callers cannot set it.
  3. The authorization is one-shot: it is used up when install_spare_part is allowed.

It also ends in these cases: it expires after ttl_seconds, a denied new request for the same
part cancels it, and an allowed abort_and_recall_pods cancels all of them. Anything unclear
(Cedar raising an error, a non-True answer) means no authorization.

`authorize` is your Cedar call, with this signature:
    authorize(principal_type, action, resource_type, resource_id, context) -> (allowed, policy_ids)
`policy_ids` are the ids Cedar reports (the forbid ids say why a request was refused).
"""
import time


class ReplacementGate:
    def __init__(self, authorize, ttl_seconds=300, clock=time.monotonic):
        if not ttl_seconds or ttl_seconds <= 0:
            raise ValueError("ttl_seconds must be a positive number")
        self._authorize = authorize
        self._ttl = ttl_seconds
        self._clock = clock
        self._grants = {}  # part_id -> time the authorization was granted

    # ---- helpers ----
    def _ask(self, principal, action, resource_type, resource_id, context):
        try:
            allowed, ids = self._authorize(principal, action, resource_type, resource_id, context)
        except Exception as e:  # Cedar failed: treat as denied
            return {"allowed": False, "policy_ids": [], "error": f"{type(e).__name__}: {e}"}
        return {"allowed": allowed is True, "policy_ids": list(ids)}

    def _has_grant(self, part_id):
        granted_at = self._grants.get(part_id)
        if granted_at is None:
            return False
        if self._clock() - granted_at > self._ttl:
            del self._grants[part_id]
            return False
        return True

    @property
    def active_grants(self):
        return sorted(p for p in list(self._grants) if self._has_grant(p))

    # ---- Tony ----
    def request_part_replacement(self, part_id, context):
        res = self._ask("Human", "request_part_replacement", "SparePart", part_id, context)
        if res["allowed"]:
            self._grants[part_id] = self._clock()
        else:
            self._grants.pop(part_id, None)
        return res

    def abort_and_recall_pods(self, fleet_id, context):
        res = self._ask("Human", "abort_and_recall_pods", "PodFleet", fleet_id, context)
        if res["allowed"]:
            self._grants.clear()
        return res

    # ---- Veronica_Core_OS ----
    def _system_step(self, action, part_id, context):
        if "replacement_authorized" in context:
            raise ValueError("replacement_authorized is set by the gate only")
        ctx = dict(context, replacement_authorized=self._has_grant(part_id))
        res = self._ask("System", action, "SparePart", part_id, ctx)
        if res["allowed"] and action == "install_spare_part":
            self._grants.pop(part_id, None)
        return res

    def remove_damaged_part(self, part_id, context):
        return self._system_step("remove_damaged_part", part_id, context)

    def launch_spare_part(self, part_id, context):
        return self._system_step("launch_spare_part", part_id, context)

    def install_spare_part(self, part_id, context):
        return self._system_step("install_spare_part", part_id, context)
