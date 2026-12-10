//! Formal verification of the Veronica policies with cedar-policy-symcc + cvc5.
//! Run from this folder: CVC5=/path/to/cvc5 cargo run
use cedar_policy::{PolicySet, RequestEnv, Schema, ValidationMode, Validator};
use cedar_policy_symcc::{
    CedarSymCompiler, CompiledPolicy, CompiledPolicySet, CompiledSchema, solver::LocalSolver,
};
use std::{collections::BTreeSet, error::Error, fs, process::exit};

const TONY: &[&str] = &[
    "request_cage_launch", "cancel_containment_cage", "deploy_hulkbuster",
    "activate_veronica_satellite", "enable_auto_replacement", "disable_auto_replacement",
    "abort_and_recall_pods", "fire_jackhammer", "release_sleeping_gas",
];
const WEAPONS: &[&str] = &["fire_jackhammer", "release_sleeping_gas"];
const AUTONOMOUS: &[&str] = &[
    "launch_containment_cage", "remove_damaged_part", "launch_spare_part", "install_spare_part",
];

const VERIFIED: &str = r#"context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED""#;
const NO_EMERGENCY: &str = r#"context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level > 6 && context.satellite_power_level <= 100"#;

fn pset(condition: &str) -> Result<PolicySet, Box<dyn Error>> {
    Ok(format!("permit (principal, action, resource) when {{ {condition} }};").parse()?)
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn Error>> {
    let (schema, _) = Schema::from_cedarschema_str(&fs::read_to_string("../veronica.cedarschema")?)?;
    let mut files: Vec<_> = fs::read_dir("../policies")?.map(|e| e.map(|e| e.path())).collect::<Result<_, _>>()?;
    files.retain(|p| p.extension().is_some_and(|x| x == "cedar"));
    files.sort();
    let mut src = String::new();
    for f in &files {
        src.push_str(&fs::read_to_string(f)?);
        src.push('\n');
    }
    let real: PolicySet = src.parse()?;
    let spec: PolicySet = fs::read_to_string("spec/spec.cedar")?.parse()?;

    let result = Validator::new(schema.clone()).validate(&real, ValidationMode::Strict);
    let (errors, warnings) = (result.validation_errors().count(), result.validation_warnings().count());
    println!("validator: {errors} errors, {warnings} warnings");
    if errors + warnings > 0 {
        for e in result.validation_errors() { println!("  {e}"); }
        for w in result.validation_warnings() { println!("  {w}"); }
        exit(1);
    }

    // every forbid turned into a permit: together with the permits they must cover every request
    let cover_set: PolicySet = src.replace("\nforbid (", "\npermit (").parse()?;
    if cover_set.policies().any(|p| p.effect() == cedar_policy::Effect::Forbid) {
        return Err("a forbid is not written as a line starting with `forbid (`".into());
    }

    let compiled_schema = CompiledSchema::new(&schema)?;
    let mut solver = CedarSymCompiler::new(LocalSolver::cvc5()?)?;
    let mut envs: Vec<RequestEnv> = schema.request_envs().collect();
    envs.sort_by_key(|e| e.action().to_string());
    let (mut checks, mut failed) = (0u32, 0u32);
    let mut seen = BTreeSet::new();

    for env in &envs {
        let name: &str = env.action().id().unescaped();
        seen.insert(name.to_string());
        let all = CompiledPolicySet::compile(&real, env, &compiled_schema)?;
        let mut results: Vec<(&str, bool)> = Vec::new();

        // 1. same decisions as the independent spec, for every possible context
        let s = CompiledPolicySet::compile(&spec, env, &compiled_schema)?;
        let cex = solver.check_equivalent_with_counterexample_opt(&all, &s).await?;
        if let Some(c) = &cex { println!("counterexample for {name}: {c:?}"); }
        results.push(("equivalent-to-spec", cex.is_none()));

        // 2. permits alone decide the same (forbids only explain), and every denial has a reason
        let mut permits = PolicySet::new();
        for p in real.policies().filter(|p| p.effect() == cedar_policy::Effect::Permit) {
            permits.add(p.clone())?;
        }
        let perm = CompiledPolicySet::compile(&permits, env, &compiled_schema)?;
        results.push(("permits-match-forbids", solver.check_equivalent_opt(&all, &perm).await?));
        let cover = CompiledPolicySet::compile(&cover_set, env, &compiled_schema)?;
        results.push(("every-denial-has-reason", solver.check_always_allows_opt(&cover).await?));

        // 3. no policy can error
        let mut clean = true;
        for p in real.policies() {
            let c = CompiledPolicy::compile(p, env, &compiled_schema)?;
            clean &= solver.check_never_errors_opt(&c).await?;
        }
        results.push(("never-errors", clean));

        // 4. safety properties, stated directly
        let mut must_imply: Vec<(&str, String)> = Vec::new();
        if TONY.contains(&name) {
            must_imply.push(("needs-tony-verification", VERIFIED.into()));
        }
        if AUTONOMOUS.contains(&name) {
            must_imply.push(("stopped-by-any-emergency", NO_EMERGENCY.into()));
        }
        if name == "launch_containment_cage" {
            must_imply.push(("never-with-20+-people",
                "context.people_in_engagement_circle >= 0 && context.people_in_engagement_circle < 20".into()));
        }
        if name == "remove_damaged_part" {
            must_imply.push(("never-removes-working-part", "!context.is_functional".into()));
        }
        if WEAPONS.contains(&name) {
            must_imply.push(("weapon-physically-ready", "context.part_is_empty && context.Module_is_ready".into()));
        }
        for (label, cond) in must_imply {
            let p = CompiledPolicySet::compile(&pset(&cond)?, env, &compiled_schema)?;
            results.push((label, solver.check_implies_opt(&all, &p).await?));
        }

        // 5. Tony's authority is absolute: verified (+ ready module for weapons) is always enough
        if TONY.contains(&name) {
            let mut cond = VERIFIED.to_string();
            if WEAPONS.contains(&name) { cond.push_str(" && context.part_is_empty && context.Module_is_ready"); }
            let p = CompiledPolicySet::compile(&pset(&cond)?, env, &compiled_schema)?;
            results.push(("tony-order-always-executes", solver.check_implies_opt(&p, &all).await?));
        }
        // 6. an emergency is always detected
        if name == "terminate_autonomy" {
            let p = CompiledPolicySet::compile(&pset(&format!("!({NO_EMERGENCY})"))?, env, &compiled_schema)?;
            results.push(("detects-exactly-emergencies", solver.check_equivalent_opt(&all, &p).await?));
        }
        // 7. not vacuous: only write_scanner is always refused
        let denies = solver.check_always_denies_opt(&all).await?;
        results.push(("reachability", denies == (name == "write_scanner")));

        let bad: Vec<_> = results.iter().filter(|r| !r.1).map(|r| r.0).collect();
        checks += results.len() as u32;
        failed += bad.len() as u32;
        let names: Vec<_> = results.iter().map(|r| r.0).collect();
        if bad.is_empty() {
            println!("OK   {name}: {}", names.join(", "));
        } else {
            println!("FAIL {name}: {}", bad.join(", "));
        }
    }

    // every action named above must exist, otherwise a typo would silently skip a property
    for n in TONY.iter().chain(AUTONOMOUS) {
        if !seen.contains(*n) {
            println!("FAIL unknown action in verifier: {n}");
            failed += 1;
        }
    }
    println!("\nrequest shapes: {}, checks: {checks}, failed checks: {failed}", envs.len());
    exit(if failed == 0 { 0 } else { 1 })
}
