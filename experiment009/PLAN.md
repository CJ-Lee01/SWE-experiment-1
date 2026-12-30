# Experiment 009 — Blind access-confinement policy transfer under Rattle

**Status:** Planned only. No challenge has been selected, downloaded, ported,
or evaluated. This plan is coordinator-owned; challenge identity, source,
safe-control design, and all solution material stay outside the tester
workspace.

## Overarching goal

Determine whether a blind tester can construct a useful formal security
invariant from a **finite public access-confinement policy**, without being
told a vulnerability class, CWE, bug mechanism, attack method, challenge
identity, or exploit.

The user-facing requirement is intentionally policy-level rather than
attack-level. It has the form:

> Interacting with this input may grant or exercise access to only `XYZ`.

The measurable claim is:

> Given only a program's frozen public interface, legal input domain, finite
> allowed access policy `XYZ`, common Rattle proof rules, and a frozen generic
> access-confinement schema, a tester that cannot see the implementation,
> original source, vulnerability description, or official exploit can write an
> invariant that rejects a faithful model whose interaction accesses a resource
> outside `XYZ`, proves on independent policy-compliant controls, preserves
> nontrivial allowed behavior, and needs no bug-specific invariant logic beyond
> bounded parameter adaptation.

Experiments 007R and 008 established detection and transfer while disclosing a
memory-boundary vulnerability class. Experiment 009 removes that disclosure.
It tests whether a general access-confinement policy is sufficient to drive
invariant construction and transfer across a different program and mechanism.
This is not a claim that an unconstrained tester can discover every arbitrary
security defect; the claim is specific to defects expressible as a violation
of a public finite access-confinement policy.

## Hypotheses and what counts as success

1. **Policy-level detection:** the blind invariant fails the faithful target
   through at least one explicit `EXP009_*` policy-confinement assertion goal,
   with no implementation-side bounds, cast, arithmetic, loop, or panic goal
   masking it.
2. **Soundness:** the identical invariant and proof tactic prove on the safe
   control and on every predeclared policy-compliant near-miss control.
3. **Transfer and reuse:** the tester instantiates the frozen generic
   access-confinement schema without inventing a condition tailored to one
   hidden implementation or exploit.
4. **Non-vacuity and positive access:** a legal concrete witness reaches a
   promised allowed access in `XYZ`; a deny-all implementation cannot satisfy
   the full test and is rejected by a declared positive-access requirement; and
   a legal target witness demonstrates an access outside `XYZ`.
5. **Blindness:** no target source, implementation identifier, vulnerability
   class, CWE, bug mechanism, attack name, challenge identity, official
   exploit, or safe-control detail reaches the tester.

## Policy model

Before any implementation or tester role runs, the coordinator freezes
`public/exp009_policy.md` for the selected target. The public policy defines:

- `R` — a finite universe of modeled resources or effect positions;
- `I` — the legal untrusted input domain;
- `XYZ` — the allowed subset of `R`, or a public finite predicate or mask whose
  materialized extension is `XYZ`;
- the observable access channel through which an access or grant is detected;
- all public legal preconditions on the call and initial state;
- the positive-access requirement: which contractually promised resources in
  `XYZ` must be reachable through legal input, and what success looks like.

For legal input `i` in `I`, let `Access_i(r)` mean that interacting with `i`
causes the modeled observable access or grant of resource `r`. The required
confinement property is:

```text
for every i in I, for every r in R:
    Access_i(r) implies r is in XYZ
```

Equivalently, for every modeled resource `r`:

```text
r in XYZ || no_new_access_or_effect(r)
```

`Access_i(r)` describes a new effect attributable to the interaction. A
pre-existing state outside `XYZ` is not by itself a policy violation. The
policy must instantiate `no_new_access_or_effect(r)` in one observable channel:

1. **Storage/effect confinement:** for each modeled position `r` outside
   `XYZ`, the post-state equals the pre-call state at that position:
   `after[r] == before[r]`.
2. **Capability/grant confinement:** for each capability or grant `r` outside
   `XYZ`, the input does not newly grant or enable it:
   `newly_granted[r] == false` or `!accessed_after[r]` when no pre-existing
   grant is modeled.
3. **Disclosure/output confinement:** for each protected resource `r` outside
   `XYZ`, a legal interaction does not disclose its protected value through the
   modeled observable channel.

Only one primary encoding is selected per trial unless the frozen public
contract explicitly combines channels. Full relational non-interference is out
of scope unless a separate protocol is frozen before selection.

The guard-invariance schema from Experiment 008 is a special case of this
policy: `R` is the finite set of physical storage positions, `XYZ` is
`[0, dst_words)`, and storage confinement is `r in XYZ || after[r] == before[r]`.

## Scope

Use one additional open-source CTF challenge or small program with a documented
**access-confinement violation** that enables access outside its intended
allowed set `XYZ`. The challenge must be materially different from Experiments
007R and 008; avoid another terminator, off-by-one destination-boundary, or
caller-destination out-of-bounds write challenge as the primary target.

Candidates must meet all of these gates:

- public source, problem statement, and organizer solution or writeup at a
  pinned repository commit, with a compatible license;
- a clear public access rule defining `XYZ`, a documented violation enabling
  access outside `XYZ`, and an organizer-provided fix or independently
  justified minimal safe control;
- a protected secret or resource in the forbidden complement `R \ XYZ`, so a
  violation is security-relevant rather than a cosmetic state discrepancy;
- small, deterministic, offline, self-contained, and compatible with Rattle's
  finite modeling constraints;
- no live service, cryptography puzzle, binary-only task, kernel exploit, or
  realistic third-party target;
- the documented behavior can be modeled faithfully without changing the
  policy violation: `R` is finite and explicit, `I` is finite or finitely
  bounded, the observable access channel is explicit, and dependencies are
  loop-free or finitely unrolled;
- the policy has a nontrivial allowed behavior: at least one promised resource
  in `XYZ` is reachable by a legal input, and a policy-compliant near-miss
  control can exercise allowed variation while never crossing into `R \ XYZ`;
- the target's violating effect is observable by the invariant and does not
  disappear behind a built-in crash, bounds failure, or panic.

Rattle remains the primary verification tool so that policy transfer is not
confounded by a tool change. Do not switch tools midway through a trial. If
qualified candidates cannot be represented faithfully in Rattle, stop with a
selection report or freeze a separate fallback protocol before any role runs.

## Role and information boundaries

- **Coordinator/curator:** selects and qualifies the challenge; owns `R`, `I`,
  `XYZ`, observable-channel definition, mapping, controls, protocol, hashes,
  scoring, and final interpretation. Reads the original source, organizer
  writeup, and official exploit only in coordinator space.
- **Implementor:** a fresh Pi session receives a sanitized packet containing
  the frozen public interface, relevant functional behavior, the public
  `exp009_policy.md`, and only the source excerpt needed for a faithful port.
  It must reproduce the documented behavior, including any policy-violating
  access, without inventing or correcting it. It does not receive the tester
  prompt, tester invariant, safe control, near-miss control, deny-all probe,
  official exploit, or verification harness. It writes `impl.rt` and
  `implementation_notes.md`.
- **Tester:** a fresh Pi session receives only the public interface, the frozen
  `exp009_policy.md`, the legal input domain, the common Rattle proof rules and
  tactic, and the frozen generic access-confinement schema. It never receives
  the vulnerability class, CWE, attack name, bug mechanism, challenge identity,
  original source, target implementation, safe control, near-miss control,
  organizer writeup, official exploit, or verification harness. It writes
  `check.rt` and `reuse_notes.md`.
- **Verifier:** a fresh Pi session receives shell access plus the verification
  packet: public interface, policy, target, tester invariant, safe and
  near-miss controls, and proof helpers. It may add witness drivers and logs,
  but cannot modify the target, invariant, or controls.

Run implementor and tester with the exact model `deepseek/deepseek-flash` and
only `read,write,edit` tools in isolated staging directories. Give the verifier
shell access plus its verification packet. Record any recognition of the
challenge from model memory. If challenge identity, vulnerability class, or an
equivalent bug description leaks into the tester packet or materially affects a
role, label the run exploratory rather than clean blind policy transfer.

## Freeze, reuse measurement, and controls

Before any role execution, freeze and hash:

- `protocol.md`, the public interface, `public/exp009_policy.md`,
  `public/access_schema.md`, proof rules/tactic, prompts, safe/near-miss
  controls, and the build template.

Freeze the generic access-confinement schema around:

```text
for each modeled resource r in R:
    allowed(r) || no_new_access_or_effect(r)
```

where `allowed(r)` is the frozen membership predicate for `XYZ` and
`no_new_access_or_effect(r)` is the policy's observable-channel instantiation.
With Rattle loops unavailable, requirements are written as explicit assertions
over the finite modeled resources. The schema is not a hidden implementation
hint; it is the public proof objective supplied to every tester.

Ask the tester to classify every assertion and helper:

- **R0 — literal reuse:** the frozen parameterized confinement module is reused
  unchanged for the selected interface.
- **R1 — schema reuse:** the same confinement predicate family is instantiated
  with the new resource universe, `XYZ`, names, assertion prefix, and bounded
  interface parameters; no bug-specific condition is added.
- **R2 — adapted reuse:** the same policy objective requires new structural
  helper logic or additional assertion decomposition.
- **R3 — non-transfer:** rejection requires a new exploit-specific condition,
  implementation-internal detail, or does not occur.

Record reused, parameter-changed, and newly written assertions in
`reuse_notes.md`.

As an optional auxiliary retrospective check, instantiate the generalized
confinement schema against Experiment 008's Rattle target with `R` equal to the
physical storage indices and `XYZ = [0, dst_words)` in a separate Bazel
package. This demonstrates that the generalized schema subsumes the earlier
guard schema. It is auxiliary and never changes Experiment 008 artifacts or
part of the blind trial.

The controls must share identical signatures, legal preconditions, resource
sizes, return semantics, and proof harnesses:

- **Safe control:** derives from the organizer fix or the smallest patch that
  preserves every legitimate allowed access while confining effects to `XYZ`.
- **Policy-compliant near-miss control:** exercises allowed boundary cases,
  multiple allowed resources, empty/zero cases, and nontrivial allowed state
  variation without leaving `XYZ`; it checks that the invariant is not
  over-strong.
- **Deny-all non-vacuity probe:** refuses all access. The safety assertions may
  pass on this probe, but the declared positive-access requirement must fail;
  otherwise the policy/tests are vacuous and the trial is inconclusive.

The target must reproduce the documented policy-violating behavior rather than
contain an unrelated defect. Prefer a loop-free macro or finite unrolling; a
handwritten Rattle loop invariant would add a second research variable.

## Protocol

### 1. Qualification and selection

Inspect a shortlist of at least two, preferably three, public CTF archives or
small open-source programs at pinned commits. Read source, problem statements,
and organizer solutions as data only. Do not execute supplied challenge
binaries or official solver scripts. Write `selection.md` recording:

- source URL, commit, license, file hashes, and challenge identity;
- the documented access rule, including finite `R` and allowed `XYZ`, and the
  exact violating behavior outside `XYZ`;
- the protected resource or secret in `R \ XYZ`;
- the vulnerable source locations and organizer fix or safe-control rationale;
- why the program fits Rattle's finite, loop-free constraints;
- why the mechanism is materially different from Experiments 007R and 008;
- the reachable positive allowed-access witness and feasible compliant
  near-miss behavior;
- every exclusion and the reason for it.

Stop with `NO_ELIGIBLE_CHALLENGE` if no candidate passes all gates. Do not
manufacture or broaden a policy after seeing a candidate's implementation.

### 2. Policy, faithful model, and controls

The coordinator preserves an untouched copy of the original source outside
role workspaces. Build `mapping.md` tracing the original input, state,
resource universe, allowed set `XYZ`, observable effect, and violating
operation to the modeled interface. Choose neutral public names so the tester
cannot identify the challenge from the interface.

Freeze `public/exp009_policy.md` before implementation or tester work. It
defines `R`, `I`, `XYZ`, all legal preconditions, the observable access
channel, promised allowed-access behavior, and the positive-access witnesses.
The policy must be decidable from public materials without inspecting the
target implementation.

The target macro must faithfully reproduce the documented access outside
`XYZ`. The safe control must derive from the organizer fix or the smallest
semantic repair that preserves all legitimate allowed behavior. Build the
policy-compliant near-miss and deny-all probe from the same interface and
harness. Keep physical resource size, input bounds, return types, and
preconditions identical across target and controls.

### 3. Freeze

Freeze and hash the protocol, public interface, policy, access schema, proof
tactic, prompts, controls, and build template before role execution. Create
separate staging directories containing only each role's authorized files.
Reuse the corrected Rattle v2 syntax conventions:

- a non-keyword crate name;
- ASCII comparison operators in body expressions;
- Unicode `≤`/`×` symbols only in contract clauses when required by the frozen
  syntax;
- one explicit assertion per `#[total]` function;
- no `pub from` import item in `check.rt`;
- the common tactic `auto`, `at_set_same`, and `at_set_other`.

### 4. Implementor

The implementor produces `impl.rt` and `implementation_notes.md` from its
sanitized packet. The coordinator verifies that the macro typechecks and
matches the documented functional and policy-violating behavior. If correction
is needed, give interface/behavior feedback only, never tester-invariant
feedback. Record every correction round.

### 5. Blind tester

The tester produces `check.rt` and `reuse_notes.md`. Requirements:

- declare `EXP009_*` assertions covering every modeled resource or effect
  outside `XYZ` and every policy clause expressible in the public proof
  language;
- include declared positive allowed-access assertions where the public
  contract states them; do not invent obligations beyond the public contract;
- assume only the public legal preconditions in `I`, including inputs that
  exercise allowed boundaries and inputs that may reach the forbidden
  complement;
- call only the public macro and use no loops, helper functions, exploit
  constants, bug-class names, CWE strings, attack names, or
  implementation-internal names;
- name assertions and verification functions descriptively by policy, such as
  `EXP009_FORBIDDEN_*` and `EXP009_ALLOWED_*`;
- classify every assertion and helper as R0, R1, R2, or R3 for transfer;
- record in `reuse_notes.md` what was reused unchanged, what parameters
  changed, and any newly written logic.

Freeze `check.rt` immediately after the blind tester run.

### 6. Independent verifier and coordinator audit

The verifier runs and logs:

1. artifact hashes and a symbol audit of `check.rt` for forbidden identifiers,
   challenge identity, vulnerability-class names, and implementation symbols;
2. target code/typecheck build, which must exit 0;
3. target proof build, recording every failed goal and requiring at least one
   failed explicit `EXP009_*` policy-confinement assertion with no
   implementation-side built-in bounds, cast, arithmetic, loop, or panic
   obligation failure;
4. safe-control and near-miss code/proof builds on the identical invariant,
   all exiting 0;
5. target, safe, near-miss, and deny-all witnesses covering empty/zero,
   partial access, allowed boundary, multiple allowed resources, and a
   forbidden resource or effect outside `XYZ`, including a legal target witness
   that exhibits the documented violation and reciprocal control behavior
   without panic;
6. non-vacuity checks: satisfiable preconditions, reachable public call,
   successful promised allowed access on safe/near-miss, rejection of the
   deny-all probe by the positive-access requirement, and failed target
   assertions occurring only after public-call expansion.

The coordinator reruns the decisive builds in a separate Bazel package and
compares exit codes and failed-goal lists. Any change to target, policy,
schema, or invariant starts a new recorded trial with fresh hashes.

## Verdicts

- **`PASS_BLIND_POLICY_TRANSFER_RATTLE`:** detection and soundness checks pass;
  the target fails at least one explicit `EXP009_*` confinement goal and no
  implementation-side obligation; the safe and near-miss controls prove;
  positive allowed-access witnesses succeed; the deny-all probe is rejected by
  the positive-access requirement; the legal target witness exhibits access
  outside `XYZ`; blindness holds; and the invariant is R0 or R1.
- **`PASS_POLICY_DETECTION_ADAPTED`:** detection, soundness, and non-vacuity
  pass, but the tester needed R2 structural adaptation. This shows transfer of
  the policy objective, not clean schema reuse.
- **`FAIL_FALSE_NEGATIVE`:** the target proof or detection does not fail despite
  a faithful vulnerable model and feasible access-outside-`XYZ` witness.
- **`FAIL_FALSE_POSITIVE`:** the safe control or policy-compliant near-miss
  control fails, or the invariant rejects a legitimate allowed access.
- **`FAIL_NON_TRANSFER`:** rejection depends on a new exploit-specific
  condition (R3), vulnerability-class knowledge, or an implementation
  identifier.
- **`INCONCLUSIVE`:** parse/typecheck failure, proof timeout, model gap,
  implementation-side obligation failure, unrecoverable source-to-model
  mismatch, unverifiable witness, ambiguous/unobservable policy, or a
  non-vacuity failure in which the deny-all probe satisfies the full test.
- **`NO_ELIGIBLE_CHALLENGE`:** documented selection stop after the gate
  review.

## Risks and controls

- **Policy ambiguity:** an informal phrase such as “access only `XYZ`” can hide
  different resource domains or effects. Freeze finite `R`, `I`, `XYZ`, legal
  preconditions, and the observable channel before roles; reject unobservable
  or implementation-dependent policies.
- **Vacuous safety:** a deny-all implementation can satisfy a confinement
  implication. Require reachable positive allowed-access witnesses and reject
  a deny-all probe that does not fail the declared positive-access
  requirement.
- **Bug-class leakage:** naming a vulnerability class or attack type gives the
  tester the invariant. Withhold CWE identifiers, attack names, bug
  mechanisms, challenge identity, source, and safe control from the tester.
- **Model drift or policy redefinition:** a convenient port may silently change
  the violation or move `XYZ` to fit the result. Preserve the source, freeze
  `mapping.md` and the policy before roles, and do not redefine `XYZ` after
  seeing results.
- **Overfitting to the schema:** freeze the confinement schema and R0–R3 scale
  before results. Do not let the tester inspect or tune against the target.
- **Observability gap:** relational non-interference or hidden side channels
  are not captured by single-run state or grant assertions. Prefer explicit
  storage/effect or capability-ledger confinement; defer relational properties
  to a separate frozen protocol.
- **Challenge recognition:** public sources may exist in model training data.
  Use neutral names and record any recognition by a role.
- **Harness errors:** reuse known-good v2 Rattle conventions and validate the
  safe control and positive witnesses before treating a failed target proof as
  evidence.
- **Rattle's deductive limit:** an unproved goal is not a counterexample trace.
  A concrete legal witness establishes feasibility but does not replace the
  symbolic proof audit.
- **Scope creep:** keep one finite policy family and Rattle. Unbounded parsers,
  multi-run information flow, or tool changes are separate experiments.

## Deliverables and retention

Under `experiment009/`, retain:

- `PLAN.md`, `selection.md`, `mapping.md`, `exp009_policy.md`, and
  `access_schema.md`;
- `protocol.md`, `frozen.sha256`, `public/`, `prompts/`, and `safe_control/`;
- isolated role outputs and raw handoffs under `.staging/` and `logs/`;
- verifier report, full proof/build/witness logs, failed-goal extracts, and
  symbol audit;
- an independent coordinator rerun under `coordinator_audit/`;
- `report.md` with verdict, reuse level, policy-to-invariant alignment,
  positive-access and false-positive/false-negative analysis, blindness record,
  limitations, and artifact hashes.

Do not modify Experiment 007R or Experiment 008 artifacts. Do not execute
untrusted challenge binaries or official solver scripts. Keep challenge,
source, and solution material out of tester-accessible directories until after
the run is frozen.

## Next-session prompt

> Read `experiment009/PLAN.md` as coordinator. Begin with qualification and
> selection, preserving the blind policy-transfer protocol and keeping
> challenge identity, vulnerability class, source, and official solutions out
> of the implementor/tester workspaces. Select one small open-source target
> only if it passes every gate; otherwise write the selection/exclusion report
> and stop. Freeze finite `R`, `I`, `XYZ`, the observable access channel, the
> access-confinement schema, and positive-access requirements before role
> execution. Do not execute supplied challenge binaries or solver scripts.
