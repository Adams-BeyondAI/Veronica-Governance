"""Keeps Tony's one-time order to start automatic spare-part replacement.

Cedar keeps no state, so "Tony already gave the order" has to live outside it. This gate holds it:

  1. Tony's enable_auto_replacement goes to Cedar. If Cedar allows it, the gate turns automatic
     replacement ON. This is the only order Tony has to give.
  2. From then on Veronica's steps (remove_damaged_part, launch_spare_part, install_spare_part, for
     any part, as many times as needed) are sent to Cedar with replacement_authorized filled in BY THE
     GATE. Callers cannot set it. Cedar still checks the conditions of every single step
     (power, empty slot, is_functional, ...), so no more orders from Tony are needed.
  3. It stays ON until one of these happens: Tony's disable_auto_replacement is allowed,
     abort_and_recall_pods is allowed, or the application calls end_mission().

The state changes only when Cedar says allow. A denied or failed Cedar call never changes it, so a
failed attempt (for example a bad voice check) can neither turn it on nor off. Anything unclear
(Cedar raising an error, a non-True answer) counts as deny.

`authorize` is your Cedar call, with this signature:
    authorize(principal_type, action, resource_type, resource_id, context) -> (allowed, policy_ids)
`policy_ids` are the ids Cedar reports (the forbid ids say why a request was refused).
"""


class ReplacementGate:
    def __init__(self, authorize):
        self._authorize = authorize
        self._enabled = False

    # ---- helpers ----
    def _ask(self, principal, action, resource_type, resource_id, context):
        try:
            allowed, ids = self._authorize(principal, action, resource_type, resource_id, context)
        except Exception as e:  # Cedar failed: treat as denied
            return {"allowed": False, "policy_ids": [], "error": f"{type(e).__name__}: {e}"}
        return {"allowed": allowed is True, "policy_ids": list(ids)}

    @property
    def auto_replacement_enabled(self):
        return self._enabled

    # ---- Tony ----
    def enable_auto_replacement(self, store_id, context):
        res = self._ask("Human", "enable_auto_replacement", "SparePartStore", store_id, context)
        if res["allowed"]:
            self._enabled = True
        return res

    def disable_auto_replacement(self, store_id, context):
        res = self._ask("Human", "disable_auto_replacement", "SparePartStore", store_id, context)
        if res["allowed"]:
            self._enabled = False
        return res

    def abort_and_recall_pods(self, fleet_id, context):
        res = self._ask("Human", "abort_and_recall_pods", "PodFleet", fleet_id, context)
        if res["allowed"]:
            self._enabled = False
        return res

    def end_mission(self):
        """The application's own off switch (no Cedar involved)."""
        self._enabled = False

    # ---- Veronica_Core_OS ----
    def _system_step(self, action, part_id, context):
        if "replacement_authorized" in context:
            raise ValueError("replacement_authorized is set by the gate only")
        ctx = dict(context, replacement_authorized=self._enabled)
        return self._ask("System", action, "SparePart", part_id, ctx)

    def remove_damaged_part(self, part_id, context):
        return self._system_step("remove_damaged_part", part_id, context)

    def launch_spare_part(self, part_id, context):
        return self._system_step("launch_spare_part", part_id, context)

    def install_spare_part(self, part_id, context):
        return self._system_step("install_spare_part", part_id, context)
