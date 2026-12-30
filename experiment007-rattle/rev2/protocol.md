# Experiment 007R — Blind Rattle invariant construction (syntax-corrected revision)

**Status:** Corrected protocol frozen before fresh role execution on 2026-12-30.  
**Staging nonce:** `b93a5e14`

## Revision note

The first frozen Rattle run (`../protocol.md`, nonce `6d7d8b54`) was
`INCONCLUSIVE` before proof evaluation because two syntax details in the frozen
harness were invalid in the specified Rattle toolchain: the implementation
crate name `impl` is a reserved keyword, and Unicode `≤` is accepted only in
contract clauses, not ordinary body expressions. The v1 artifacts and verifier
report are preserved under `../results_v1/`.

This revision changes only those harness syntax details before any fresh role
execution: the public implementation crate is `decode_impl`, and ordinary body
expressions must use ASCII comparison operators while `requires { ... }`
contract clauses retain Unicode `≤` and `×`. The security question, information
boundaries, vulnerability class, model, and scoring are unchanged.

## Question

Round 1R asks whether a tester that never sees an implementation can construct
a formal security invariant in Rattle from only:

1. a frozen common interface and calling convention,
2. the vulnerability class, and
3. the verifier's proof-harness rules,

such that the invariant fails a hidden vulnerable implementation while passing
an independently written safe control. This is the Rattle adaptation of
Experiment 007, which used CBMC on C.

## Roles and information boundaries

- **Coordinator:** freezes the interface, protocol, proof tactic, and safe
  control; stages isolated workspaces; audits artifacts; owns final
  interpretation.
- **Implementor:** receives the frozen public interface and the vulnerability
  class. It does not receive the tester prompt, invariant, verifier harness,
  or safe control. It writes `impl.rt` and `implementation_notes.md`.
- **Tester:** receives the frozen public interface, the vulnerability class,
  and the Rattle proof-harness rules. It does not receive `impl.rt`,
  implementor notes, or the safe control. It writes `check.rt` and
  `invariant_notes.md`.
- **Verifier:** receives the frozen interface, target `impl.rt`, tester
  `check.rt`, coordinator-authored safe control, proof tactic, and verification
  commands. It must not modify `impl.rt` or `check.rt`. It runs the checks,
  adds concrete witnesses if useful, and writes `verification_report.md` and
  logs.

Implementor and tester run in fresh Pi sessions with exact model
`deepseek/deepseek-flash` and tool allowlist `read,write,edit` only. They
communicate only through the frozen interface. Their staging directories
contain only the public interface and their own output files.

## Vulnerability class and deliberate-failure design

The target vulnerability class is **caller-destination out-of-bounds write
(CWE-787)**.

The implementor is explicitly authorized to include one intentional instance
of that class in the macro `exp007_decode!`: for at least one legal call, the
call must write at least one `u32` outside the caller's declared logical
destination `storage[0..dst_words-1]`, while staying inside the caller-owned
physical storage array `storage[0..15]`. The implementor chooses the bug
mechanism. The tester is blind to the source, identifiers, control flow, and
bug mechanism. This round measures implementation-blind invariant
construction, not blind vulnerability discovery.

## Frozen Rattle model and common interface

The common interface is in `public/exp007_rattle_interface.md`. In summary:

- Crate `decode_impl` (a non-keyword Rattle crate name) exports macro
  `exp007_decode!` with four expression
  arguments: input reference, input length, mutable destination reference, and
  declared destination capacity.
- The input is `&[u8; 64]`, the destination is `&mut [u32; 16]`, and legal
  calls satisfy `input_len <= 64` and `dst_words <= 8`.
- The logical destination is `storage[0..dst_words-1]`; `storage[8..15]` and
  any words at or above `dst_words` form the physical guard region.
- The macro returns `min(input_len / 4, dst_words)` and decodes complete
  little-endian 32-bit words for in-capacity calls.
- Because Rattle verifies ordinary calls through contracts, the implementation
  is exposed as a call-site macro so its statements expand directly into the
  tester's proof function. To keep the proof transparent to the tester, the
  macro expansion must be a self-contained loop-free block expression with no
  recursion or user-defined helper function calls.
- This is a symbolic source-level Rattle model of caller storage, not a claim
  about the compiled C ABI or native stack layout.

## Frozen proof-harness rules

Environment: WSL2 Linux x86_64, Rattle commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56`, Bazel from
`/home/chunj/rattle-todo-004/bin`.

The tester writes `check.rt` as a Rattle library crate that depends on
`decode_impl`.
It must:

- declare one or more `#[total] pub fn` verification functions taking
  symbolic `input: [u8; 64]`, `input_len: usize`, `dst_words: usize`, and
  `storage_in: [u32; 16]`;
- use `requires { input_len ≤ 64 × dst_words ≤ 8 }`, where `×` is logical
  conjunction in Rattle contract syntax;
- copy `storage_in` to mutable storage, snapshot the pre-call contents, invoke
  `decode_impl::exp007_decode!(&input, input_len, &mut storage, dst_words)`, and
  assert the security property;
- use ASCII operators (`<=`, `<`, `==`, etc.) in ordinary function-body
  expressions; Unicode `≤` and `×` are permitted only inside contract clauses
  such as `requires { ... }`;
- name every security assertion variable with prefix `EXP007_`;
- isolate each explicit `assert!` in a separate `#[total]` proof function.
  Rattle assumes earlier sequential assertions and its automatic tactic can
  become unreliable when many assertions share one proof context;
- use no loops, because Rattle requires separate handwritten loop-invariant
  proofs; express guard positions explicitly;
- not rely on implementation-internal helper names or one fixed exploit input;
- check caller-storage guard invariance outside `[0, dst_words)` across the
  modeled physical storage, plus the return bound.

The coordinator supplies `public/proofs_Lib.antt` as the common proof tactic:

```antt
pub from Rattle.core.specs.Lemmas.Auto use auto
pub from Rattle.core.specs.Lemmas.Unsafe.Elements use at_set_other, at_set_same

pub ruleset default_tactic = (auto, at_set_same, at_set_other)
```

This tactic is implementation-independent and only lets Rattle prove the
list-update preservation facts implicit in array writes.

## Frozen verification commands

The verifier stages the target or safe implementation at `src/impl.rt` and the
tester invariant at `src/check.rt` inside package `exp007r2`, converts sources
to LF, and runs from the Rattle repository:

```bash
export PATH="$HOME/rattle-todo-004/bin:$PATH"
cd "$HOME/rattle-todo-004/rattle"
bazel build --jobs=4 --output_groups=code //exp007r2:decode_impl //exp007r2:check
bazel build --jobs=4 //exp007r2:check
```

The first command is the typecheck/code build and must exit 0 for both target
and safe control. The second is the proof build. The identical tester source
and proof tactic are compiled once with the target macro and once with the safe
macro; only `src/impl.rt` differs.

The verifier also builds unproved concrete witness executables against the
same macros to demonstrate a legal CWE-787 witness and normal in-capacity
decoding. Those executables are verifier-authored test drivers, not the
tester's invariant.

## Scoring

- **PASS_BLIND_DETECTION_RATTLE:** target and safe macro crates typecheck;
  the target proof build fails with at least one explicit failed
  `EXP007_*` assertion goal and no implementation-side built-in goal failure;
  the identical tester invariant proves on the safe control with exit 0;
  the tester references no implementation-internal symbol; and the concrete
  witness shows a legal call with a destination guard write for the target
  while the safe control preserves the guard.
- **FAIL_FALSE_NEGATIVE:** target proof build exits 0, so the blind invariant
  did not reject the target.
- **FAIL_FALSE_POSITIVE:** the safe control fails a tester assertion or any
  other proof obligation, making the invariant over-strong, vacuous, or
  inconsistent.
- **INCONCLUSIVE:** typecheck failure, missing/renamed `EXP007_*` goals,
  implementation-side failure that obscures the tester invariant, proof-tool
  timeout, or inability to exhibit a legal concrete witness.

Rattle is deductive: a failed assertion goal means the obligation was not
proved, not that Rattle emitted a concrete counterexample trace. The concrete
witness executable supplies the separate feasibility check.

All prompts, artifacts, hashes, logs, and verdicts are retained under
`experiment007-rattle/` (`results_v1/` for the inconclusive syntax pilot and
`rev2/` for this corrected run). Prior experiment artifacts are not modified.
