# Veronica Governance

Policy-as-code for **Veronica**, the Hulkbuster armor system, written in [Cedar](https://www.cedarpolicy.com/).
A fan-made, fictional project set in the Marvel universe.

---

## Project Overview

This repository decides, with Cedar policies, what two parties may do during a Hulkbuster mission:

- **Tony Stark** (`Human`), who gives the orders.
- **Veronica_Core_OS** (`System`), the armor's operating system, which carries out Tony's orders and also acts on its own in a few narrow, explicitly listed cases.

Cedar only answers **allow** or **deny**, and reports which policies decided. Everything around that
(running the action, showing the area and route to Tony, collecting the facts the policies read) belongs to the
application that calls Cedar.

| | |
|---|---|
| Actions | 20 |
| Entity types | 11 (2 principals, 9 resources) |
| Policies | 47 (15 permits, 32 forbids) |

```
veronica-governance/
├── README.txt
├── veronica.cedarschema                      # entities, actions, and the context each action needs
├── policies/
│   ├── 01_hunt_tracking_and_containment.cedar
│   ├── 02_deployment.cedar
│   └── 03_combat.cedar
├── replacement_gate.py                       # keeps Tony's one-time order for automatic replacement
├── audit_log.py                              # hash-chained record of every decision
└── verification/                             # formal verification (see its README)
```

---

## Design Philosophy

- **Default deny.** Nothing is allowed unless a permit says so. A missing or wrong fact means a refusal.
- **Tony decides the dangerous things.** Deploying the armor, activating the satellite, canceling the cage,
  recalling pods and every weapon are Tony-only. Veronica has no independent authority over them.
- **Veronica's autonomy is small and written down.** Tracking, running the scanners, launching the
  containment cage, and automatic spare-part replacement after one order from Tony. Anything not listed is denied.
- **Emergencies stop Veronica's physical actions.** Tony out of the suit, a neural state other than
  STRESSED/TACTICAL_FOCUS, unverified integrity, or power at 6% or less (or above 100%) blocks the cage and part
  replacement. Tracking and scanner reading continue.
- **Tony's verified order is absolute.** No crowd or power limit applies to him; weapons only need to be physically ready.
- **Every Tony order is verified.** Voice, suit and neural checks (see the table below) apply to all of his orders.
- **Fail-closed, with readable refusals.** Each permit carries its full conditions, and each condition also has
  its own forbid that exists only to name the reason. If a forbid were lost, the action would still be refused
  correctly; only the reason would be lost.
- **Integers for power.** `satellite_power_level` is a whole percentage, so there is no gap between "6% or less"
  and "7% or more".

---

## Mission Timeline

The policies follow the order of a mission, one file per stage.

### Stage 1: The hunt (`01_hunt_tracking_and_containment.cedar`)

| Action | Who | Allowed when |
|---|---|---|
| `confirm_hulk_presence`, `search_hulk`, `prepare_tracking` | Veronica | `gamma_spectral_signature` is between 0.85 and 1.0, `hulk_is_there` is true, `civilian_privacy_filter` is true |
| `read_scanner` | Veronica | Always (permanent) |
| `execute_scanner` | Veronica | `satellite_power_level` from 25 to 100 |
| `write_scanner` | nobody | Never. The scanners are read and execute only |
| `launch_containment_cage` | Veronica | `hulk_in_targeted_point`, 0 to 19 people in the circle, no emergency |
| `request_cage_launch` | Tony | Tony verification |
| `cancel_containment_cage` | Tony | Tony verification |

### Stage 2: Deployment (`02_deployment.cedar`)

| Action | Who | Allowed when |
|---|---|---|
| `deploy_hulkbuster` | Tony | Tony verification |
| `activate_veronica_satellite` | Tony | Tony verification |

### Stage 3: Combat (`03_combat.cedar`)

| Action | Who | Allowed when |
|---|---|---|
| `enable_auto_replacement` | Tony | Tony verification. One order; during an emergency the gate does not switch replacement on |
| `disable_auto_replacement` | Tony | Tony verification (any power level) |
| `remove_damaged_part` | Veronica | Tony's one-time order is on (`replacement_authorized`), damaged part still installed (`damaged_part_is_empty` is false), `is_functional` is false (the part has fully failed; a part that still works, even a little, is left in place), Tony in the suit with a valid neural state and verified integrity (no voice check), power >= 7 |
| `launch_spare_part`, `install_spare_part` | Veronica | Tony's one-time order is on (`replacement_authorized`), `damaged_part_is_empty` is true, Tony in the suit with a valid neural state and verified integrity (no voice check), power >= 7 |
| `abort_and_recall_pods` | Tony | Tony verification (any power level) |
| `fire_jackhammer`, `release_sleeping_gas` | Tony | Tony verification, `part_is_empty`, `Module_is_ready`. Crowd warnings are the application's job |
| `terminate_autonomy` | Veronica | Allowed exactly when there is an emergency; the gate then switches replacement off |

---

## Governance Architecture

**Principals.** `Veronica::Human` (Tony Stark) and `Veronica::System` (Veronica_Core_OS).

**Resources.** `Zone`, `Scanner`, `ContainmentCage`, `Hulkbuster`, `Satellite`, `SparePart`, `SparePartStore`, `PodFleet`, `Weapon`.

**Tony verification.** Every Tony order needs all four of these in its context:

| Attribute | Must be |
|---|---|
| `Cryptographic_Voice_Watermarking` | `true` |
| `Tony_In_Suit_Active` | `true` |
| `Cortical_Neural_Oscillation` | `"STRESSED"` or `"TACTICAL_FOCUS"` |
| `cortical_oscillation.integrity_status` | `"VERIFIED"` |

Veronica's automatic replacement steps check the last three rows too (suit, neural state, integrity), but not the voice
check, since there is no voice order at that point.

**Context comes from the application.** The policies read facts such as `hulk_is_there`,
`satellite_power_level` or `people_in_engagement_circle` from the request context. How those facts are measured
is outside this repository; the policies trust what they are given.

**Automatic replacement and `replacement_gate.py`.** Tony gives one verified order, `enable_auto_replacement`.
After that Veronica removes, launches and installs spare parts on her own, for any part and as many times as
needed, with no further orders. Cedar keeps no state, so `replacement_gate.py` remembers that the order was given:

1. Tony's `enable_auto_replacement` goes to Cedar. If it is allowed, the gate turns automatic replacement on.
2. Veronica's steps go to Cedar with `replacement_authorized` filled in by the gate. Callers cannot set it.
   Cedar still checks every step on its own: power, empty slot, and `is_functional` for removals.
3. It stays on until Tony's `disable_auto_replacement` or `abort_and_recall_pods` is allowed, the application
   calls `end_mission()`, or an emergency occurs. After an emergency Tony has to order it again. The application
   should call `check_emergency(...)` on every sensor update.
4. A denied or failed order from Tony changes nothing. In the emergency check, an error or a missing reading
   counts as an emergency.

---

## Audit Log

Cedar records nothing, so `audit_log.py` does. Wrap your Cedar call once and use the wrapped one everywhere:

```python
log = AuditLog("veronica_audit.jsonl", on_warning=show_to_tony)
authorize = log.wrap(cedar_authorize)
gate = ReplacementGate(authorize, on_event=log.event)
```

Every decision is recorded (time, who, action, readings, allow or deny, policy ids), plus automatic replacement
turning on or off. If a record cannot be written, Veronica's physical actions are refused; Tony's orders, tracking and
the emergency check keep Cedar's answer and raise a warning. A damaged log file counts as unwritable.
Check a log with `audit_log.verify(path, expected_last_hash)`. Do not commit log files.

---

## Policy Structure

Every policy has an `@id` (`<stage>.permit.<name>` or `<stage>.forbid.<reason>`) and an `@reason`.

A permit holds the complete conditions:

```cedar
@id("combat.permit.weapon_normal")
@reason("Tony's weapon order is verified and the module can fire.")
permit (
  principal is Veronica::Human,
  action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas"],
  resource is Veronica::Weapon
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.part_is_empty &&
  context.Module_is_ready
};
```

and each condition has a matching forbid that names the reason for a refusal:

```cedar
@id("combat.forbid.module_not_ready")
@reason("The weapon module is not ready.")
forbid (
  principal,
  action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas"],
  resource
) unless {
  context.Module_is_ready
};
```

Cedar forbids override permits, and a refusal lists every forbid that matched, so an order that fails
two conditions reports both. The four Tony verification forbids are repeated in each stage file so that every
file stands on its own.

Reading a refusal: look at the policy ids Cedar returns. `hunt.forbid.cage_crowd` means the
circle was too crowded for Veronica to launch the cage. Some Cedar tooling reports positional ids (`policy0`, `policy1`, ...) instead of
`@id`; the annotations are in the files either way.

---

## Technology

- **Cedar**: schema (`veronica.cedarschema`) and policies (`policies/*.cedar`).
- **Python 3**: `replacement_gate.py` and its exhaustive proof. No third-party packages.
- **Rust, `cedar-policy-symcc` and cvc5**: formal verification in `verification/` (see its README).

To validate with the Cedar CLI, put the policies in one file first, since the CLI takes a single policy file:

```bash
cat policies/*.cedar > /tmp/veronica-all.cedar
cedar validate --schema veronica.cedarschema --policies /tmp/veronica-all.cedar
```

Exact flags depend on your Cedar CLI version (for example `--schema-format`); check `cedar validate --help`.

To run the formal verification, see `verification/README.md`.

---

## Limitations

- **Verification trusts its inputs.** It proves the decision logic, not that sensor facts are true, and the spec
  was written by the same author as the policies.
- **`replacement_gate.py` is not connected to Cedar yet.** It expects an `authorize(...)` function that calls your
  Cedar setup; the expected signature is at the top of the file.
- **Some rules were filled in where the original spec was silent:** `gamma_spectral_signature` above 1.0, a negative
  people count and power above 100% are treated as invalid readings.
- **`decimal` support depends on your Cedar version.** The bare `decimal` type works with `cedar-policy` 4.15.0;
  if an older tool rejects it, use `__cedar::decimal` in the schema.
- **Attribute names keep their original casing** (`Tony_In_Suit_Active`, `Module_is_ready`, ...). Cedar is case-sensitive.
- **The audit log is tamper-evident, not tamper-proof.** Editing or removing a record in the middle is detected.
  Cutting records off the end, or rewriting the whole file, is detected only against a `last_hash` kept elsewhere.
  One process per log file.

---

## Disclaimer & Credits

This is an unofficial fan project. Veronica, the Hulkbuster, Tony Stark and the related names are Marvel characters
and property of Marvel / Disney. This project is not affiliated with, endorsed by, or connected to them. Everything
here is fictional and written for learning policy-as-code.

Cedar is an open-source policy language by Amazon Web Services.

Upcoming versions or Repos could potentially adopt dogwood language.
Dogwood is an open-source authorization policy language by AWS that extends Cedar with temporal logic to govern AI agent workflows and action sequences.

Architect by Adam 
 Implementation by Claude

Author: <!-- AdamAshour -->

