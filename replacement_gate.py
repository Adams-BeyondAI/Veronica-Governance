"""Keeps Tony's one-time order to start automatic spare-part replacement.

Cedar keeps no state, so "Tony already gave the order" has to live outside it. This gate holds it:

  1. Tony's enable_auto_replacement goes to Cedar. If Cedar allows it, the gate turns automatic
     replacement ON. This is the only order Tony has to give.
  2. From then on Veronica's steps (remove_damaged_part, launch_spare_part, install_spare_part, for
     any part, as many times as needed) are sent to Cedar with replacement_authorized filled in BY THE
     GATE. Callers cannot set it. Cedar still checks the conditions of every single step
     (power, empty slot, is_functional, ...), so no more orders from Tony are needed.
  3. It stays ON until one of these happens: Tony's disable_auto_replacement is allowed,
     abort_and_recall_pods is allowed, the application calls end_mission(), or an EMERGENCY occurs.
  4. Emergency = Cedar allows terminate_autonomy. The gate asks before every step, on enable, and when
     the application calls check_emergency (call it on every sensor update: the gate only sees what it
     is shown). After an emergency, only a new order from Tony turns replacement on again.

A denied or failed order from Tony never changes the state, so a failed attempt (for example a bad
voice check) can neither turn it on nor off. For orders and steps, anything unclear counts as deny.
For the emergency check, anything unclear (an error, a missing reading) counts as an emergency.

`authorize` is your Cedar call, with this signature:
    authorize(principal_type, action, resource_type, resource_id, context) -> (allowed, policy_ids)
`policy_ids` are the ids Cedar reports (the forbid ids say why a request was refused).
"""


EMERGENCY_KEYS = ("Tony_In_Suit_Active", "Cortical_Neural_Oscillation",
                  "cortical_oscillation", "satellite_power_level")


class ReplacementGate:
    def __init__(self, authorize, on_event=None):
        self._authorize = authorize
        self._on_event = on_event
        self._enabled = False
        self._store_id = "main"

    # ---- helpers ----
    def _set(self, enabled, reason):
        changed = enabled != self._enabled
        self._enabled = enabled
        if changed and self._on_event:
            try:
                self._on_event("auto_replacement_on" if enabled else "auto_replacement_off",
                               {"reason": reason})
            except Exception:  # logging must never stop the state change
                pass

    def _ask(self, principal, action, resource_type, resource_id, context):
        try:
            allowed, ids = self._authorize(principal, action, resource_type, resource_id, context)
        except Exception as e:  # Cedar failed: treat as denied
            return {"allowed": False, "policy_ids": [], "error": f"{type(e).__name__}: {e}"}
        return {"allowed": allowed is True, "policy_ids": list(ids)}

    @property
    def auto_replacement_enabled(self):
        return self._enabled

    # ---- Automatic termination ----
    def check_emergency(self, context):
        """True if there is an emergency (or it cannot be ruled out). Turns replacement off if so."""
        if any(k not in context for k in EMERGENCY_KEYS):
            emergency = True
        else:
            res = self._ask("System", "terminate_autonomy", "SparePartStore", self._store_id,
                            {k: context[k] for k in EMERGENCY_KEYS})
            emergency = res["allowed"] or "error" in res
        if emergency:
            self._set(False, "emergency")
        return emergency

    # ---- Tony ----
    def enable_auto_replacement(self, store_id, context):
        res = self._ask("Human", "enable_auto_replacement", "SparePartStore", store_id, context)
        if res["allowed"]:
            self._store_id = store_id
            emergency = self.check_emergency(context)
            self._set(not emergency, "emergency" if emergency else "tony_order")
            res["terminated_by_emergency"] = emergency
        return res

    def disable_auto_replacement(self, store_id, context):
        res = self._ask("Human", "disable_auto_replacement", "SparePartStore", store_id, context)
        if res["allowed"]:
            self._set(False, "tony_disable")
        return res

    def abort_and_recall_pods(self, fleet_id, context):
        res = self._ask("Human", "abort_and_recall_pods", "PodFleet", fleet_id, context)
        if res["allowed"]:
            self._set(False, "pod_recall")
        return res

    def end_mission(self):
        """The application's own off switch (no Cedar involved)."""
        self._set(False, "end_mission")

    # ---- Veronica_Core_OS ----
    def _system_step(self, action, part_id, context):
        if "replacement_authorized" in context:
            raise ValueError("replacement_authorized is set by the gate only")
        self.check_emergency(context)
        ctx = dict(context, replacement_authorized=self._enabled)
        return self._ask("System", action, "SparePart", part_id, ctx)

    def remove_damaged_part(self, part_id, context):
        return self._system_step("remove_damaged_part", part_id, context)

    def launch_spare_part(self, part_id, context):
        return self._system_step("launch_spare_part", part_id, context)

    def install_spare_part(self, part_id, context):
        return self._system_step("install_spare_part", part_id, context)
