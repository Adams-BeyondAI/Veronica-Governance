# Formal verification

Two proofs, no hand-written test cases.

## 1. Policies (`src/main.rs`, cedar-policy-symcc + cvc5)

Checked for **every possible context** of each of the 20 request shapes:

- equivalent to `spec/spec.cedar`, a separate restatement of the requirements;
- forbids never change a decision, every denial has a reason, no policy can error;
- every Tony order needs verification, and a verified order always executes (weapons also need a ready module);
- no autonomous physical action during an emergency;
- Veronica never launches the cage with 20 or more people, never removes a working part;
- `terminate_autonomy` is allowed exactly when there is an emergency;
- only `write_scanner` is always refused.

Needs Rust 1.85+ and [cvc5 1.3.1](https://github.com/cvc5/cvc5/releases/tag/cvc5-1.3.1).

```bash
cd verification
export CVC5=/absolute/path/to/cvc5
cargo run
```

Expected last line: `request shapes: 20, checks: 127, failed checks: 0`.

## 2. Gate (`gate_proof.py`)

`python3 gate_proof.py` runs the real `replacement_gate.py` from both states, for every method and every kind of
Cedar answer, with a failing event logger. It also checks the audit wrapper for every kind of action and answer, with
the log working and failing. Expected: `gate transitions checked: 1280, failed: 0` and
`audit wrapper cases checked: 72, failed: 0`. The hash chain itself is not covered by this proof.

## Not covered

Truth of the sensor facts, how often the application calls `check_emergency`, concurrent calls to the gate, and
whether the requirements themselves are what you meant.
