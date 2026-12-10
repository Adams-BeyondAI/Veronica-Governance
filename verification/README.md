# Formal verification with cedar-policy-symcc

This folder checks the Veronica policies **mathematically**, for every possible request, not just for sample cases.
It uses [`cedar-policy-symcc`](https://crates.io/crates/cedar-policy-symcc), Cedar's symbolic compiler, which turns
the policies into logic formulas and asks the SMT solver cvc5 to find a request that breaks a property. If none exists, the
property holds for all requests of that shape. If one exists, it is printed as a counterexample.

## What is checked

For each of the 21 request shapes (principal, action, resource) in `veronica.cedarschema`:

1. **Cedar's validator**: every policy type-checks against the schema (0 errors, 0 warnings expected).
2. **Equivalent to the spec**: the real policies allow exactly the same requests as `spec/spec.cedar`, a separate
   restatement of the requirements written from the original description, not generated from the policy files.
   This covers both directions: nothing extra is allowed and nothing required is refused.
3. **Permits and forbids agree**: a request that a permit allows is never blocked by one of the reason forbids.
4. **Every denial has a reason**: whenever the permits do not allow a request, at least one forbid matches it.
5. **Never errors**: no policy can fail while being evaluated.

## Run it

You need Rust 1.85 or newer and **cvc5 1.3.1** (the version `cedar-policy-symcc` 0.9.1 expects; get the release
binary for your platform from https://github.com/cvc5/cvc5/releases/tag/cvc5-1.3.1).

```bash
export CVC5=/path/to/cvc5          # absolute path to the cvc5 1.3.1 executable
cd verification
cargo run
```

On success it prints one line per action with `spec=EQUIV`, `permit/forbid=CONSISTENT`,
`every-denial-has-reason=YES`, `never-errors=YES`, and ends with `failed checks: 0` (exit code 0). On a failure it
exits with code 1 and prints a counterexample for the spec check.

Optional arguments: `cargo run -- <schema> <policies dir> <spec file> [action name]`.

## What this does not cover

- The spec is an independent restatement, but it was written by the same author as the policies. If a requirement
  was misunderstood in both, the check passes. Read `spec/spec.cedar` against your intent.
- The facts the policies read (`hulk_is_there`, `satellite_power_level`, ...) are assumed to be correct. The
  verification is about the decision logic, not about measuring those facts.
- `replacement_gate.py` is Python and is not covered here.
- Policy ids reported by this Cedar API are positional (`policy0`, `policy1`, ...), not the `@id` annotations.
