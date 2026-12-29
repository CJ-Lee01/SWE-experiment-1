import Weather.Cache

open Weather

namespace JudgeRace

/-- Compile-time check of the required R5 entry point signature. -/
private def resolveSharedSig :
    IO.Ref (FeedCache String) → Nat → Bool → IO Nat →
      IO (Except String String) → (String → String) → IO (FeedState String) :=
  Weather.resolveShared

structure Stats where
  pass : IO.Ref Nat
  fail : IO.Ref Nat

def report (st : Stats) (label : String) (ok : Bool) (detail : String := "") : IO Unit := do
  if ok then
    st.pass.modify (· + 1)
    IO.println s!"PASS {label}"
  else
    st.fail.modify (· + 1)
    let suffix := if detail.isEmpty then "" else s!" | {detail}"
    IO.println s!"FAIL {label}{suffix}"

def guarded (st : Stats) (label : String) (action : IO Unit) : IO Unit := do
  try
    action
  catch e =>
    report st s!"{label}_exception" false (toString e)

partial def waitTask {α : Type} (task : Task (Except IO.Error α)) (steps : Nat)
    : IO (Option (Except IO.Error α)) := do
  if ← IO.hasFinished task then
    pure (some (← IO.wait task))
  else
    match steps with
    | 0 => pure none
    | n + 1 =>
        IO.sleep 10
        waitTask task n

/-- Older success completes after a newer success committed while it was in flight. -/
def testOlderSuccess (st : Stats) : IO Unit := do
  guarded st "R5_older_success_out_of_order" do
    let cacheRef ← IO.mkRef ({} : FeedCache String)
    let clock ← IO.mkRef 1000
    let fetches ← IO.mkRef 0
    let innerStateRef ← IO.mkRef (none : Option (FeedState String))
    let task ← IO.asTask do
      let outer ← Weather.resolveShared cacheRef 60000 false
        (clock.get)
        (do
          fetches.modify (· + 1)
          let inner ← Weather.resolveShared cacheRef 60000 false
            (clock.get)
            (do
              fetches.modify (· + 1)
              pure (.ok "new"))
            (fun s => s!"ts-{s}")
          innerStateRef.set (some inner)
          pure (.ok "old"))
        (fun s => s!"ts-{s}")
      let follow ← Weather.resolveShared cacheRef 60000 false
        (pure 1001)
        (do
          fetches.modify (· + 1)
          pure (.ok "should-not-fetch"))
        (fun s => s!"ts-{s}")
      pure (outer, follow)
    match ← waitTask task 200 with
    | none =>
        report st "R5_older_success_overlap_completes" false
          "timeout: fetch serialization or reentrant deadlock"
    | some (.error e) =>
        report st "R5_older_success_overlap_completes" false s!"IO error: {e}"
    | some (.ok (outer, follow)) => do
        let n ← fetches.get
        let c ← cacheRef.get
        let innerOpt ← innerStateRef.get
        report st "R5_overlapping_fetches_allowed_count_2"
          (n == 2) s!"fetches={n}"
        match innerOpt with
        | some inner =>
            report st "R5_inner_newer_call_returns_fresh_new"
              (inner.status == .fresh && inner.data == some "new"
                && inner.lastSuccessAt == some "ts-new" && inner.error.isNone)
              s!"state={repr inner}"
        | none =>
            report st "R5_inner_newer_call_returns_fresh_new" false
              "inner state was not recorded"
        report st "R5_older_success_does_not_overwrite_newer_cache"
          (c.lastGood == some "new" && c.lastSuccessAt == some "ts-new"
            && c.lastSuccessMonoMs == some 1000 && c.lastError.isNone)
          s!"cache={repr c} outer={repr outer}"
        report st "R5_subsequent_read_reuses_new_no_fetch"
          (n == 2 && follow.status == .fresh && follow.data == some "new"
            && follow.lastSuccessAt == some "ts-new" && follow.error.isNone)
          s!"fetches={n} state={repr follow}"

/-- Older failure completes after a newer success committed while it was in flight. -/
def testOlderFailure (st : Stats) : IO Unit := do
  guarded st "R5_older_failure_out_of_order" do
    let cacheRef ← IO.mkRef ({} : FeedCache String)
    let clock ← IO.mkRef 2000
    let fetches ← IO.mkRef 0
    let task ← IO.asTask do
      Weather.resolveShared cacheRef 60000 false
        (clock.get)
        (do
          fetches.modify (· + 1)
          let _ ← Weather.resolveShared cacheRef 60000 false
            (clock.get)
            (do
              fetches.modify (· + 1)
              pure (.ok "newer"))
            (fun s => s!"ts-{s}")
          pure (.error "older-boom"))
        (fun s => s!"ts-{s}")
    match ← waitTask task 200 with
    | none =>
        report st "R5_older_failure_overlap_completes" false
          "timeout: fetch serialization or reentrant deadlock"
    | some (.error e) =>
        report st "R5_older_failure_overlap_completes" false s!"IO error: {e}"
    | some (.ok _) => do
        let n ← fetches.get
        let c ← cacheRef.get
        report st "R5_older_failure_overlapping_fetches_count_2"
          (n == 2) s!"fetches={n}"
        report st "R5_older_failure_does_not_overwrite_newer_cache"
          (c.lastGood == some "newer" && c.lastSuccessAt == some "ts-newer"
            && c.lastSuccessMonoMs == some 2000 && c.lastError.isNone)
          s!"cache={repr c}"

end JudgeRace

open JudgeRace in
def main (_args : List String) : IO Unit := do
  let pass ← IO.mkRef 0
  let fail ← IO.mkRef 0
  let st : Stats := { pass, fail }
  IO.println "RACE release=5"
  testOlderSuccess st
  testOlderFailure st
  let p ← pass.get
  let f ← fail.get
  IO.println s!"SUMMARY release=5 pass={p} fail={f}"
  (← IO.getStdout).flush
  IO.Process.exit 0
