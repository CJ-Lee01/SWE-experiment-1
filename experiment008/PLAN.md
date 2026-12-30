# Experiment 008 — Blind invariant transfer to a second CTF

**Status:** Planned only. No second challenge has been selected, downloaded,
ported, or evaluated. This plan is coordinator-owned; challenge identity and
all solution material stay outside the implementor and tester workspaces.

## Overarching goal

Determine whether implementation-blind security invariants can be **reused
across independent CTF programs**, not merely formulated successfully once for
Experiment 007R.

The measurable claim is:

> Given only a new program's frozen public interface, its declared vulnerability
> class, the common proof rules, and the reusable invariant schema from Round
> 1, a tester that cannot see the implementation, original source, or official
> exploit can write an invariant that rejects a faithful model of a second
> open-source CTF's documented vulnerable program, passes an independent safe
> control, and needs no new bug-specific invariant logic beyond bounded
> parameter adaptation.

Experiment 007R established feasibility for one hand-shaped CWE-787 target.
Experiment 008 tests independence, transfer, and reuse on another challenge.
Raw detection on a second challenge is useful, but the decisive question is
whether the same security-invariant family transfers without being rewritten
around one exploit.

## Hypotheses and what counts as success

1. **Detection:** the blind invariant fails the faithful target through at least
   one explicit `EXP008_*` assertion goal, with no implementation-side bounds,
   cast, arithmetic, loop, or panic goal masking it.
2. **Soundness:** the identical invariant and proof tactic prove on the safe
   control, and on any predeclared in-bounds near-miss control.
3. **Transfer:** the tester reuses the Round 1 guard-invariance schema rather
   than inventing a new property tailored to the hidden implementation.
4. **Non-vacuity:** the preconditions are satisfiable, the target call is
   reachable, and a legal concrete witness exhibits the violating behavior.
5. **Blindness:** no target source, implementation identifier, challenge name,
   official exploit, or safe-control detail reaches the tester.

## Scope

Use one additional open-source CTF challenge with a documented
**caller-destination out-of-bounds write (CWE-787)** or a closely related
declared-capacity boundary violation. Keeping the vulnerability family fixed
makes the transfer test meaningful: the invariant should carry over because the
security property is the same, even though the program, parsing logic, control
flow, and bug mechanism differ.

The challenge must meet all of these gates:

- public source, problem statement, and organizer solution or writeup at a
  pinned repository commit;
- a clear behavioral rule, a documented violation of that rule, and an
  organizer-provided fix or an independently justified minimal safe control;
- small, deterministic, offline, self-contained, and license-compatible;
- no live service, cryptography puzzle, binary-only task, kernel exploit, or
  realistic third-party target;
- the documented bug can be modeled faithfully under Rattle's constraints
  without changing the vulnerability: physical storage is explicit, logical
  capacity is separate, dependencies are loop-free or finitely unrolled, and
  the vulnerable access stays inside the modeled physical array;
- the bug mechanism is materially different from Experiment 007R's simple
  "always write `storage[dst_words]`" mechanism. Prefer a length calculation,
  loop-bound, truncation, offset, or boundary-condition flaw.

Do not switch verification tools midway through a trial. Rattle is the primary
tool so that transfer is not confounded by a tool change. If two qualified
candidates cannot be represented in Rattle, stop with a selection report or
freeze a separate CBMC fallback protocol.

## Role and information boundaries

- **Coordinator/curator:** selects and qualifies the challenge, owns licenses,
  hashes, protocol, safe control, scoring, and final interpretation. Reads the
  original source and official exploit only in coordinator space.
- **Implementor:** receives a sanitized packet containing the frozen public
  interface, the relevant functional behavior, the declared vulnerability
  class, and the allowed source excerpt if needed for a faithful port. It does
  not receive the tester prompt, tester invariant, safe control, official
  exploit script, or verification strategy. It writes the target `impl.rt` and
  implementation notes.
- **Tester:** receives only the new public interface, the vulnerability class,
  the common Rattle proof rules, and the frozen Round 1 reusable invariant
  schema. It never sees the original source, challenge name, target
  implementation, safe control, organizer writeup, or exploit. It writes
  `check.rt` and reuse notes.
- **Verifier:** receives the frozen interface, target, tester invariant, safe
  control, proof harness, and helper commands. It may add witness drivers and
  logs but cannot modify target, invariant, or safe control.

Run implementor and tester in fresh Pi sessions with model
`deepseek/deepseek-flash`; give them only `read,write,edit` in isolated staging
directories. Give the verifier shell access plus the verification packet.
Record any recognition of the public challenge from model memory. If challenge
identity leaks or recognition materially affects a role, label the run
exploratory rather than clean blind transfer.

## Reuse measurement

Before any role execution, freeze the Round 1 reusable schema as a short public
document: for declared capacity `d`, physical caller storage `a`, pre-call
snapshot `a0`, and return value `r`, assert preservation of every modeled guard
word outside `[0, d)` and `r <= d`, under only the public legal preconditions.
This is a schema, not a hidden implementation hint.

Ask the tester to classify every part of the new invariant:

- **R0 — literal reuse:** the same parameterized invariant module is reused
  unchanged.
- **R1 — schema reuse:** the same predicate family is instantiated with new
  storage/capacity bounds; no bug-specific condition is added.
- **R2 — adapted reuse:** the same security objective requires new structural
  helper logic or additional explicit guard decomposition.
- **R3 — non-transfer:** rejection requires a new exploit-specific condition or
  does not occur.

The tester must record reused, parameter-changed, and newly written assertions
in `reuse_notes.md`. Where interfaces can be normalized without changing
semantics, also instantiate the same generic guard-invariant library on both
the Experiment 007R target and the new CTF target as a retrospective
cross-program check.

## Protocol

### 1. Qualification and selection

Inspect a shortlist of at least two, preferably three, public CTF archives at
pinned commits. Read source and organizer solutions as data only. Do not
execute supplied binaries or exploit scripts. Write `selection.md` recording:

- source URL, commit, license, file hashes, and challenge identity;
- the documented security rule and exact violating behavior;
- the vulnerable source locations and organizer fix or safe-control rationale;
- why the program fits Rattle and why the bug mechanism differs from Round 1;
- exclusions and the reason for each exclusion.

Stop if no candidate passes all gates. Do not manufacture a vulnerability to
keep the round moving.

### 2. Faithful model and safe control

The coordinator preserves an untouched copy of the original source outside
role workspaces. Build `mapping.md` tracing the original vulnerable operation
to the modeled interface and physical/logical bounds. Choose neutral public
names so the tester cannot identify the CTF from the interface.

The target macro must reproduce the documented vulnerability, not merely
contain an unrelated CWE-787 write. The safe control must derive from the
organizer fix or the smallest patch that preserves all legitimate behavior.
Both use identical signatures, preconditions, physical storage sizes, return
semantics, and proof harnesses. Prefer a loop-free macro or finite unrolling; a
handwritten Rattle loop invariant would add a second research variable.

Add an optional in-bounds near-miss control: it may mutate `storage[0..d)` but
must never touch guards. This checks that the blind invariant is not
over-strong.

### 3. Freeze

Freeze and hash the protocol, public interface, proof tactic, safe control,
reuse schema, prompts, and build template before role execution. Create
separate staging directories containing only each role's authorized files.
Use the corrected syntax conventions from Experiment 007R v2: a non-keyword
crate name, ASCII comparison operators in body expressions, Unicode `≤`/`×`
only in contract clauses, one explicit assertion per `#[total]` function, and
the `at_set_same`/`at_set_other` tactic.

### 4. Implementor

The implementor produces `impl.rt` and `implementation_notes.md` from its
sanitized packet. The coordinator first verifies that the macro typechecks and
matches the documented functional and vulnerability behavior. If correction
is needed, use interface/behavior feedback only, never tester invariant
feedback. Record every correction round.

### 5. Blind tester

The tester produces `check.rt` and `reuse_notes.md`. Requirements:

- declare `EXP008_*` assertions covering all modeled guard positions outside
  `[0, dst_words)` and the return upper bound;
- assume only the public legal preconditions, including calls where the input
  contains more words than `dst_words`;
- call only the public macro and use no loops, helper functions, exploit
  constants, or implementation-internal names;
- name each assertion and verification function, and classify reuse level
  R0–R3 for each part of the invariant.

Freeze `check.rt` immediately after the blind tester run.

### 6. Independent verifier and coordinator audit

The verifier runs and logs:

1. artifact hashes and a symbol audit of `check.rt`;
2. target code/typecheck build, which must exit 0;
3. target proof build, recording every failed goal and requiring at least one
   failed `EXP008_*` assertion with no implementation-side built-in failure;
4. safe-control code and proof builds on the identical invariant, both exit 0;
5. target and safe concrete witnesses covering zero, partial, exact-capacity,
   clamped, and boundary calls, including a legal input that triggers the
   documented bug class;
6. non-vacuity checks: satisfiable preconditions, reachable call, no
   implementation panic, and failed assertions only after the macro expansion.

The coordinator reruns the decisive builds in a separate Bazel package and
compares exit codes and failed goals. Any change to target or invariant starts
a new recorded trial with fresh hashes.

## Verdicts

- **`PASS_BLIND_TRANSFER_RATTLE`:** full detection and soundness checks pass,
  the target fails only explicit `EXP008_*` goals, the safe control proves, the
  concrete witness is legal and feasible, blindness holds, and the invariant is
  R0 or R1.
- **`PASS_DETECTION_ADAPTED`:** detection and safe control pass, but the tester
  needed R2 structural adaptation. This shows transfer of the security
  objective, not clean schema reuse.
- **`FAIL_FALSE_NEGATIVE`:** target proof or detection does not fail despite a
  faithful vulnerable model and feasible witness.
- **`FAIL_FALSE_POSITIVE`:** safe control or in-bounds near-miss control fails.
- **`FAIL_NON_TRANSFER`:** rejection depends on a new exploit-specific
  condition (R3) or on an implementation identifier.
- **`INCONCLUSIVE`:** parse/typecheck failure, proof timeout, model gap,
  implementation-side obligation failure, uncorrected source/port mismatch, or
  unverifiable witness.
- **`NO_ELIGIBLE_CHALLENGE`:** documented selection stop after the gate review.

## Risks and controls

- **Model drift:** a convenient port may silently change the CTF bug. Freeze a
  source-to-model mapping, preserve the original source, and compare the
  organizer fix against the safe control.
- **Challenge recognition:** public sources may exist in model training data.
  Withhold challenge identity from the tester, neutralize symbols, and record
  any recognition by the implementor or verifier.
- **Overfitting to Round 1:** freeze the reuse schema and measure R0–R3 before
  seeing results. Do not let the tester inspect or tune against the target.
- **Harness errors:** reuse the known-good v2 Rattle conventions and validate
  the safe control before evaluating a failed target proof.
- **Rattle's deductive limit:** an unproved goal is not a counterexample trace.
  The concrete witness establishes feasibility; it does not replace the audit.
- **Scope creep:** if the selected challenge requires a new vulnerability class
  or a new verifier tool, finish Round 2 with the same-class transfer first.
  A different-class challenge is a separate experiment, not evidence of direct
  invariant reuse.

## Deliverables and retention

Under `experiment008/`, retain:

- `PLAN.md`, `selection.md`, `mapping.md`, and `reuse_schema.md`;
- `protocol.md`, `frozen.sha256`, `public/`, `prompts/`, and `safe_control/`;
- isolated role outputs and raw handoffs under `.staging/` and `logs/`;
- verifier report, full proof/build/witness logs, and failed-goal extracts;
- an independent coordinator rerun under `coordinator_audit/`;
- `report.md` with verdict, reuse level, requirement alignment, false-positive
  and false-negative analysis, blindness record, limitations, and artifact
  hashes.

Do not modify Experiment 007R artifacts. Do not execute untrusted challenge
binaries or official solver scripts. Keep challenge and solution material out
of tester-accessible directories until after the run is frozen.

## Next-session prompt

> Read `experiment008/PLAN.md` as coordinator. Begin with qualification and
> selection, preserving the blind protocol and keeping official solutions out
> of implementor/tester workspaces. Select one small open-source CTF challenge
> only if it passes every gate; otherwise write the selection/exclusion report
> and stop. After selection, freeze the interface and reuse schema before role
> execution. Do not execute supplied challenge binaries or solver scripts.
