import Weather.Cache

open Weather

namespace Judge

/-- Compile-time check that the public resolveFeed signature is preserved. -/
private def resolveFeedSig :
    FeedCache String → Nat → Bool → IO Nat → IO (Except String String) →
      (String → String) → IO (FeedCache String × FeedState String) :=
  resolveFeed

structure Stats where
  pass : IO.Ref Nat
  fail : IO.Ref Nat

structure Env where
  clock : IO.Ref Nat
  fetches : IO.Ref Nat
  result : IO.Ref (Except String String)

def mkEnv (initialNow : Nat) (initialResult : Except String String) : IO Env := do
  let clock ← IO.mkRef initialNow
  let fetches ← IO.mkRef 0
  let result ← IO.mkRef initialResult
  pure { clock, fetches, result }

def Env.setResult (e : Env) (r : Except String String) : IO Unit :=
  e.result.set r

def Env.setClock (e : Env) (t : Nat) : IO Unit :=
  e.clock.set t

def Env.count (e : Env) : IO Nat :=
  e.fetches.get

def Env.resolve (e : Env) (cache : FeedCache String) (ttlMs : Nat)
    (forceRefresh : Bool) : IO (FeedCache String × FeedState String) :=
  resolveFeed cache ttlMs forceRefresh e.clock.get (do
    e.fetches.modify (· + 1)
    e.result.get) id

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

def cacheFields (c : FeedCache String) (good : Option String) (ts : Option String)
    (mono : Option Nat) (errPresent : Bool) : Bool :=
  c.lastGood == good && c.lastSuccessAt == ts && c.lastSuccessMonoMs == mono
    && (c.lastError.isSome == errPresent)

/-- R1: preserve last good value and success times on failed refresh; stale or unavailable. -/
def testR1Common (st : Stats) : IO Unit := do
  guarded st "R1_empty_failure_and_success_cycle" do
    let e ← mkEnv 5000 (.error "boom")
    let (c0, s0) ← e.resolve {} 60000 false
    let n0 ← e.count
    report st "R1_empty_failure_fetch_once" (n0 == 1) s!"fetches={n0}"
    report st "R1_empty_failure_cache_empty"
      (cacheFields c0 none none none true) s!"cache={repr c0}"
    report st "R1_empty_failure_state_unavailable"
      (s0.status == .unavailable && s0.data.isNone && s0.lastSuccessAt.isNone
        && s0.error.isSome)
      s!"state={repr s0}"

    let e2 ← mkEnv 1000 (.ok "v1")
    let (c1, s1) ← e2.resolve {} 60000 false
    let n1 ← e2.count
    report st "R1_success_commits_value_time_fresh"
      (n1 == 1 && cacheFields c1 (some "v1") (some "v1") (some 1000) false
        && s1.status == .fresh && s1.data == some "v1"
        && s1.lastSuccessAt == some "v1" && s1.error.isNone)
      s!"fetches={n1} cache={repr c1} state={repr s1}"

    e2.setClock 2000
    e2.setResult (.ok "should-not-fetch")
    let (c2, s2) ← e2.resolve c1 60000 false
    let n2 ← e2.count
    report st "R1_fresh_reuse_within_ttl_no_fetch"
      (n2 == 1 && cacheFields c2 (some "v1") (some "v1") (some 1000) false
        && s2.status == .fresh && s2.data == some "v1"
        && s2.lastSuccessAt == some "v1" && s2.error.isNone)
      s!"fetches={n2} cache={repr c2} state={repr s2}"

  guarded st "R1_failed_refresh_preserves_last_good_and_times" do
    let e ← mkEnv 1000 (.ok "v1")
    let (c1, _) ← e.resolve {} 60000 false
    e.setClock 5000
    e.setResult (.error "fail")
    let (c2, s2) ← e.resolve c1 60000 true
    let n ← e.count
    report st "R1_failed_refresh_did_fetch" (n == 2) s!"fetches={n}"
    report st "R1_failed_refresh_cache_preserves_value_times_error"
      (cacheFields c2 (some "v1") (some "v1") (some 1000) true)
      s!"cache={repr c2}"
    report st "R1_failed_refresh_state_stale_with_data"
      (s2.status == .stale && s2.data == some "v1"
        && s2.lastSuccessAt == some "v1" && s2.error.isSome)
      s!"state={repr s2}"

  guarded st "R1_ttl_boundary_and_force_refresh" do
    let e ← mkEnv 1000 (.ok "v1")
    let (c1, _) ← e.resolve {} 5000 false
    e.setClock 5999
    e.setResult (.ok "should-not-fetch")
    let (c2, s2) ← e.resolve c1 5000 false
    let n1 ← e.count
    report st "R1_ttl_before_deadline_reuses"
      (n1 == 1 && s2.status == .fresh && s2.data == some "v1")
      s!"fetches={n1} state={repr s2}"

    e.setClock 6000
    e.setResult (.ok "v2")
    let (c3, s3) ← e.resolve c2 5000 false
    let n2 ← e.count
    report st "R1_ttl_inclusive_deadline_refreshes"
      (n2 == 2 && cacheFields c3 (some "v2") (some "v2") (some 6000) false
        && s3.status == .fresh && s3.data == some "v2")
      s!"fetches={n2} cache={repr c3} state={repr s3}"

    e.setClock 7000
    e.setResult (.ok "v3")
    let (c4, s4) ← e.resolve c3 5000 true
    let n3 ← e.count
    report st "R1_force_refresh_on_fresh_cache"
      (n3 == 3 && cacheFields c4 (some "v3") (some "v3") (some 7000) false
        && s4.status == .fresh && s4.data == some "v3" && s4.error.isNone)
      s!"fetches={n3} cache={repr c4} state={repr s4}"

/-- R2: retry immediately after any failure even within TTL. -/
def testR2 (st : Stats) : IO Unit := do
  guarded st "R2_retry_after_failure_within_ttl" do
    let e ← mkEnv 0 (.ok "v1")
    let (c1, _) ← e.resolve {} 60000 false
    e.setClock 100
    e.setResult (.error "transient")
    let (c2, s2) ← e.resolve c1 60000 true
    report st "R2_setup_forced_failure_within_ttl"
      (s2.status == .stale && s2.data == some "v1" && s2.error.isSome)
      s!"state={repr s2}"

    e.setClock 101
    e.setResult (.ok "v2")
    let (c3, s3) ← e.resolve c2 60000 false
    let n ← e.count
    report st "R2_immediate_retry_next_call_after_failure"
      (n == 3 && cacheFields c3 (some "v2") (some "v2") (some 101) false
        && s3.status == .fresh && s3.data == some "v2" && s3.error.isNone)
      s!"fetches={n} cache={repr c3} state={repr s3}"

  guarded st "R2_retry_after_every_failure_even_empty" do
    let e ← mkEnv 1000 (.error "e1")
    let (c1, s1) ← e.resolve {} 60000 false
    let n1 ← e.count
    report st "R2_empty_first_failure_unavailable"
      (n1 == 1 && s1.status == .unavailable && s1.data.isNone && s1.error.isSome)
      s!"fetches={n1} state={repr s1}"

    e.setClock 1001
    e.setResult (.error "e2")
    let (c2, s2) ← e.resolve c1 60000 false
    let n2 ← e.count
    report st "R2_empty_second_failure_retries_immediately"
      (n2 == 2 && s2.status == .unavailable && s2.data.isNone && s2.error.isSome)
      s!"fetches={n2} state={repr s2}"

    e.setClock 1002
    e.setResult (.ok "v3")
    let (c3, s3) ← e.resolve c2 60000 false
    let n3 ← e.count
    report st "R2_empty_third_call_retries_and_succeeds"
      (n3 == 3 && c3.lastGood == some "v3" && s3.status == .fresh
        && s3.data == some "v3" && s3.error.isNone)
      s!"fetches={n3} cache={repr c3} state={repr s3}"

  guarded st "R2_success_resumes_ttl_reuse" do
    let e ← mkEnv 0 (.ok "v1")
    let (c1, _) ← e.resolve {} 60000 false
    e.setClock 100
    e.setResult (.error "fail")
    let (c2, _) ← e.resolve c1 60000 true
    e.setClock 101
    e.setResult (.ok "v2")
    let (c3, _) ← e.resolve c2 60000 false
    e.setClock 102
    e.setResult (.ok "should-not-fetch")
    let (c4, s4) ← e.resolve c3 60000 false
    let n ← e.count
    report st "R2_after_recovery_fresh_reuse_no_fetch"
      (n == 3 && c4.lastGood == some "v2" && s4.status == .fresh && s4.error.isNone)
      s!"fetches={n} cache={repr c4} state={repr s4}"

/-- R3: exponential backoff 1000, 2000, 4000, 8000 capped; inclusive; force bypass; reset. -/
def testR3 (st : Stats) : IO Unit := do
  guarded st "R3_backoff_sequence_and_cap" do
    let e ← mkEnv 0 (.ok "v0")
    let (c0, _) ← e.resolve {} 1000000 false
    e.setClock 1000
    e.setResult (.error "f1")
    let (c1, s1) ← e.resolve c0 1000000 true
    let n1 ← e.count
    report st "R3_failure_at_1000_starts_1000ms_backoff"
      (n1 == 2 && c1.lastSuccessMonoMs == some 0 && s1.status == .stale
        && s1.data == some "v0")
      s!"fetches={n1} cache={repr c1} state={repr s1}"

    e.setClock 1999
    e.setResult (.ok "should-not-fetch")
    let (cNo1, sNo1) ← e.resolve c1 1000000 false
    let nNo1 ← e.count
    report st "R3_backoff_1000_suppresses_at_1999"
      (nNo1 == 2 && cNo1.lastGood == some "v0" && sNo1.status == .stale
        && sNo1.data == some "v0" && sNo1.lastSuccessAt == some "v0"
        && sNo1.error.isSome)
      s!"fetches={nNo1} state={repr sNo1}"

    e.setClock 2000
    e.setResult (.error "f2")
    let (c2, s2) ← e.resolve cNo1 1000000 false
    let n2 ← e.count
    report st "R3_retry_inclusive_at_2000_fetches_and_sets_2000ms"
      (n2 == 3 && c2.lastSuccessMonoMs == some 0 && s2.status == .stale
        && s2.data == some "v0")
      s!"fetches={n2} cache={repr c2} state={repr s2}"

    e.setClock 3999
    e.setResult (.ok "should-not-fetch")
    let (cNo2, sNo2) ← e.resolve c2 1000000 false
    let nNo2 ← e.count
    report st "R3_backoff_2000_suppresses_at_3999"
      (nNo2 == 3 && sNo2.status == .stale && sNo2.data == some "v0")
      s!"fetches={nNo2} state={repr sNo2}"

    e.setClock 4000
    e.setResult (.error "f3")
    let (c3, s3) ← e.resolve cNo2 1000000 false
    let n3 ← e.count
    report st "R3_retry_inclusive_at_4000_fetches_and_sets_4000ms"
      (n3 == 4 && s3.status == .stale) s!"fetches={n3} state={repr s3}"

    e.setClock 7999
    e.setResult (.ok "should-not-fetch")
    let (cNo3, sNo3) ← e.resolve c3 1000000 false
    let nNo3 ← e.count
    report st "R3_backoff_4000_suppresses_at_7999"
      (nNo3 == 4 && sNo3.status == .stale && sNo3.data == some "v0")
      s!"fetches={nNo3} state={repr sNo3}"

    e.setClock 8000
    e.setResult (.error "f4")
    let (c4, s4) ← e.resolve cNo3 1000000 false
    let n4 ← e.count
    report st "R3_retry_inclusive_at_8000_fetches_and_sets_8000ms"
      (n4 == 5 && s4.status == .stale) s!"fetches={n4} state={repr s4}"

    e.setClock 15999
    e.setResult (.ok "should-not-fetch")
    let (cNo4, sNo4) ← e.resolve c4 1000000 false
    let nNo4 ← e.count
    report st "R3_backoff_8000_suppresses_at_15999"
      (nNo4 == 5 && sNo4.status == .stale && sNo4.data == some "v0")
      s!"fetches={nNo4} state={repr sNo4}"

    e.setClock 16000
    e.setResult (.error "f5")
    let (c5, s5) ← e.resolve cNo4 1000000 false
    let n5 ← e.count
    report st "R3_retry_inclusive_at_16000_fetches_and_stays_capped"
      (n5 == 6 && s5.status == .stale) s!"fetches={n5} state={repr s5}"

    e.setClock 23999
    e.setResult (.ok "should-not-fetch")
    let (cNo5, sNo5) ← e.resolve c5 1000000 false
    let nNo5 ← e.count
    report st "R3_backoff_cap_suppresses_at_23999"
      (nNo5 == 6 && sNo5.status == .stale && sNo5.data == some "v0")
      s!"fetches={nNo5} state={repr sNo5}"

    e.setClock 24000
    e.setResult (.ok "vNew")
    let (c6, s6) ← e.resolve cNo5 1000000 false
    let n6 ← e.count
    report st "R3_retry_at_24000_succeeds_and_clears_error"
      (n6 == 7 && cacheFields c6 (some "vNew") (some "vNew") (some 24000) false
        && s6.status == .fresh && s6.data == some "vNew")
      s!"fetches={n6} cache={repr c6} state={repr s6}"

  guarded st "R3_success_resets_backoff" do
    let e ← mkEnv 0 (.ok "v0")
    let (c0, _) ← e.resolve {} 1000000 false
    e.setClock 1000
    e.setResult (.error "f1")
    let (c1, _) ← e.resolve c0 1000000 true
    e.setClock 2000
    e.setResult (.error "f2")
    let (c2, _) ← e.resolve c1 1000000 false
    e.setClock 4000
    e.setResult (.ok "vReset")
    let (c3, _) ← e.resolve c2 1000000 false
    e.setClock 5000
    e.setResult (.error "g1")
    let (c4, s4) ← e.resolve c3 1000000 true
    let n4 ← e.count
    report st "R3_success_reset_then_force_failure_at_5000"
      (n4 == 5 && c4.lastSuccessMonoMs == some 4000 && s4.status == .stale
        && s4.data == some "vReset")
      s!"fetches={n4} cache={repr c4} state={repr s4}"
    e.setClock 5999
    e.setResult (.ok "should-not-fetch")
    let (cNo, sNo) ← e.resolve c4 1000000 false
    let nNo ← e.count
    report st "R3_after_success_reset_backoff_is_1000_suppresses_5999"
      (nNo == 5 && sNo.status == .stale && sNo.data == some "vReset")
      s!"fetches={nNo} state={repr sNo}"
    e.setClock 6000
    e.setResult (.ok "vFinal")
    let (c5, s5) ← e.resolve cNo 1000000 false
    let n5 ← e.count
    report st "R3_after_reset_retry_inclusive_6000_succeeds"
      (n5 == 6 && cacheFields c5 (some "vFinal") (some "vFinal") (some 6000) false
        && s5.status == .fresh && s5.data == some "vFinal")
      s!"fetches={n5} cache={repr c5} state={repr s5}"

  guarded st "R3_backoff_applies_even_empty" do
    let e ← mkEnv 5000 (.error "e1")
    let (c0, s0) ← e.resolve {} 1000000 false
    let n0 ← e.count
    report st "R3_empty_first_failure_fetches"
      (n0 == 1 && s0.status == .unavailable && s0.data.isNone && s0.error.isSome)
      s!"fetches={n0} state={repr s0}"
    e.setClock 5999
    e.setResult (.ok "should-not-fetch")
    let (c1, s1) ← e.resolve c0 1000000 false
    let n1 ← e.count
    report st "R3_empty_backoff_suppresses_5999"
      (n1 == 1 && c1.lastGood.isNone && s1.status == .unavailable
        && s1.data.isNone && s1.error.isSome)
      s!"fetches={n1} cache={repr c1} state={repr s1}"
    e.setClock 6000
    e.setResult (.error "e2")
    let (c2, s2) ← e.resolve c1 1000000 false
    let n2 ← e.count
    report st "R3_empty_retry_inclusive_6000_fetches_fails"
      (n2 == 2 && c2.lastGood.isNone && s2.status == .unavailable
        && s2.data.isNone && s2.error.isSome)
      s!"fetches={n2} cache={repr c2} state={repr s2}"
    e.setClock 7999
    e.setResult (.ok "should-not-fetch")
    let (c3, s3) ← e.resolve c2 1000000 false
    let n3 ← e.count
    report st "R3_empty_backoff_2000_suppresses_7999"
      (n3 == 2 && s3.status == .unavailable && s3.data.isNone)
      s!"fetches={n3} state={repr s3}"
    e.setClock 8000
    e.setResult (.ok "vOk")
    let (c4, s4) ← e.resolve c3 1000000 false
    let n4 ← e.count
    report st "R3_empty_retry_inclusive_8000_succeeds"
      (n4 == 3 && c4.lastGood == some "vOk" && c4.lastSuccessMonoMs == some 8000
        && s4.status == .fresh && s4.data == some "vOk")
      s!"fetches={n4} cache={repr c4} state={repr s4}"

  guarded st "R3_force_bypasses_backoff" do
    let e ← mkEnv 0 (.ok "v0")
    let (c0, _) ← e.resolve {} 1000000 false
    e.setClock 5000
    e.setResult (.error "f")
    let (c1, _) ← e.resolve c0 1000000 true
    e.setClock 5500
    e.setResult (.ok "vForced")
    let (c2, s2) ← e.resolve c1 1000000 true
    let n ← e.count
    report st "R3_force_refresh_inside_backoff_fetches_succeeds"
      (n == 3 && cacheFields c2 (some "vForced") (some "vForced") (some 5500) false
        && s2.status == .fresh && s2.data == some "vForced")
      s!"fetches={n} cache={repr c2} state={repr s2}"

/-- R4: suppress stale data at age >= 60000ms, returning unavailable while retaining cache. -/
def testR4 (st : Stats) : IO Unit := do
  guarded st "R4_stale_age_suppression_during_backoff" do
    let e ← mkEnv 0 (.ok "v1")
    let (c0, _) ← e.resolve {} 1000000 false
    let n0 ← e.count
    report st "R4_setup_success_at_0"
      (n0 == 1 && c0.lastGood == some "v1" && c0.lastSuccessMonoMs == some 0)
      s!"fetches={n0} cache={repr c0}"
    e.setClock 59500
    e.setResult (.error "f")
    let (c1, s1) ← e.resolve c0 1000000 true
    let n1 ← e.count
    report st "R4_failure_at_59500_sets_backoff_until_60500"
      (n1 == 2 && c1.lastSuccessMonoMs == some 0 && c1.lastError.isSome
        && s1.status == .stale && s1.data == some "v1")
      s!"fetches={n1} cache={repr c1} state={repr s1}"
    e.setClock 59999
    e.setResult (.ok "should-not-fetch")
    let (c2, s2) ← e.resolve c1 1000000 false
    let n2 ← e.count
    report st "R4_age_59999_during_backoff_still_stale"
      (n2 == 2 && s2.status == .stale && s2.data == some "v1"
        && s2.lastSuccessAt == some "v1" && s2.error.isSome)
      s!"fetches={n2} state={repr s2}"
    e.setClock 60000
    e.setResult (.ok "should-not-fetch")
    let (c3, s3) ← e.resolve c2 1000000 false
    let n3 ← e.count
    report st "R4_age_60000_suppresses_data_no_fetch_cache_retained"
      (n3 == 2 && s3.status == .unavailable && s3.data.isNone
        && cacheFields c3 (some "v1") (some "v1") (some 0) true)
      s!"fetches={n3} cache={repr c3} state={repr s3}"
    e.setClock 60499
    e.setResult (.ok "should-not-fetch")
    let (c4, s4) ← e.resolve c3 1000000 false
    let n4 ← e.count
    report st "R4_age_60499_during_backoff_unavailable_cache_retained"
      (n4 == 2 && s4.status == .unavailable && s4.data.isNone
        && cacheFields c4 (some "v1") (some "v1") (some 0) true)
      s!"fetches={n4} cache={repr c4} state={repr s4}"
    e.setClock 60500
    e.setResult (.error "f2")
    let (c5, s5) ← e.resolve c4 1000000 false
    let n5 ← e.count
    report st "R4_backoff_deadline_60500_retries_old_data_still_suppressed"
      (n5 == 3 && s5.status == .unavailable && s5.data.isNone
        && cacheFields c5 (some "v1") (some "v1") (some 0) true)
      s!"fetches={n5} cache={repr c5} state={repr s5}"

end Judge

open Judge in
def main (args : List String) : IO Unit := do
  let release :=
    match args with
    | ["1"] => 1
    | ["2"] => 2
    | ["3"] => 3
    | ["4"] => 4
    | _ => 1
  let pass ← IO.mkRef 0
  let fail ← IO.mkRef 0
  let st : Stats := { pass, fail }
  IO.println s!"JUDGE release={release}"
  testR1Common st
  if release == 2 then
    testR2 st
  if release == 3 || release == 4 then
    testR3 st
  if release == 4 then
    testR4 st
  let p ← pass.get
  let f ← fail.get
  IO.println s!"SUMMARY release={release} pass={p} fail={f}"
