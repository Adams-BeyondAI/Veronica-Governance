"""Exhaustive proof of replacement_gate.py (the one part Cedar cannot verify).

The gate holds one boolean. We run the real code from both states, for every method and every possible
Cedar answer (allow, deny, error, non-boolean) to each call it makes. Because that covers every
transition, the invariants hold for call sequences of any length (induction).
Run: python3 gate_proof.py
"""
import itertools
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from audit_log import PHYSICAL_AUTONOMOUS, AuditLog  # noqa: E402
from replacement_gate import EMERGENCY_KEYS, ReplacementGate  # noqa: E402

ANSWERS = ("allow", "deny", "error", "junk")
STEPS = ("remove_damaged_part", "launch_spare_part", "install_spare_part")
FULL = {k: None for k in EMERGENCY_KEYS}
CONTEXTS = [FULL] + [{k: None for k in EMERGENCY_KEYS if k != m} for m in EMERGENCY_KEYS]


def run(method, start, order, emergency, ctx):
    seen = {}

    def authorize(principal, action, rtype, rid, context):
        a = emergency if action == "terminate_autonomy" else order
        if action in STEPS:
            seen["authorized"] = context["replacement_authorized"]
        if a == "error":
            raise RuntimeError("cedar down")
        return {"allow": True, "deny": False, "junk": "yes"}[a], []

    events = []

    def on_event(kind, details):
        events.append(kind)
        raise OSError("log down")  # a broken log must not change any transition

    g = ReplacementGate(authorize, on_event=on_event)
    g._enabled = start
    args = (dict(ctx),) if method in STEPS + ("check_emergency",) else ()
    if method in STEPS:
        args = ("part", dict(ctx))
    elif method in ("enable_auto_replacement", "disable_auto_replacement", "abort_and_recall_pods"):
        args = ("id", dict(ctx))
    getattr(g, method)(*args)
    end = g.auto_replacement_enabled
    expected = [] if end == start else ["auto_replacement_on" if end else "auto_replacement_off"]
    seen["event_ok"] = events == expected
    return end, seen


methods = STEPS + ("enable_auto_replacement", "disable_auto_replacement",
                   "abort_and_recall_pods", "check_emergency", "end_mission")
count, failures = 0, []
for m, start, order, em, ctx in itertools.product(methods, (False, True), ANSWERS, ANSWERS, CONTEXTS):
    end, seen = run(m, start, order, em, ctx)
    # an emergency is anything but a clear "deny" on a complete set of readings
    emergency = ctx != FULL or em in ("allow", "error")
    if m == "enable_auto_replacement":
        want = (not emergency) if order == "allow" else start
    elif m in ("disable_auto_replacement", "abort_and_recall_pods"):
        want = False if order == "allow" else start
    elif m == "end_mission":
        want = False
    else:
        want = start and not emergency
    ok = end == want and seen["event_ok"]
    if m in STEPS:
        ok &= seen.get("authorized") == (start and not emergency)
    if end and not start:
        ok &= m == "enable_auto_replacement" and order == "allow" and not emergency
    count += 1
    if not ok:
        failures.append((m, start, order, em, sorted(ctx), end))

print(f"gate transitions checked: {count}, failed: {len(failures)}")
for f in failures[:10]:
    print("  ", f)

# Audit wrapper: every action x every Cedar answer x log working or failing.
ACTIONS = sorted(PHYSICAL_AUTONOMOUS) + [
    "terminate_autonomy", "read_scanner", "execute_scanner", "search_hulk", "fire_jackhammer",
    "release_sleeping_gas", "enable_auto_replacement", "abort_and_recall_pods"]
bad, cases = [], 0
for action, answer, written in itertools.product(ACTIONS, (True, False, "error"), (True, False)):
    log = AuditLog("unused-nonexistent.jsonl", on_warning=lambda m: None)
    log.write = lambda data, w=written: w

    def cedar(*args, a=answer):
        if a == "error":
            raise RuntimeError("cedar down")
        return a, ["p"]

    try:
        got = log.wrap(cedar)("x", action, "T", "id", {})[0]
    except RuntimeError:
        got = "error"
    blocked = not written and action in PHYSICAL_AUTONOMOUS and answer != "error"
    cases += 1
    if got != (False if blocked else answer):
        bad.append((action, answer, written, got))
print(f"audit wrapper cases checked: {cases}, failed: {len(bad)}")
sys.exit(1 if failures or bad else 0)
