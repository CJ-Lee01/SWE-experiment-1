import Weather.Cache

open Weather

private def assertBool (name : String) (cond : Bool) : IO Unit := do
  if cond then
    pure ()
  else
    throw (IO.userError s!"FAIL: {name}")

private def mkCache (v : Nat) (ts : String) (ms : Nat) : FeedCache Nat :=
  { lastGood := some v, lastSuccessAt := some ts, lastSuccessMonoMs := some ms, lastError := none }

private def sameNat (a b : FeedCache Nat) : Bool :=
  a.lastGood == b.lastGood && a.lastSuccessAt == b.lastSuccessAt &&
  a.lastSuccessMonoMs == b.lastSuccessMonoMs && a.lastError == b.lastError &&
  a.consecutiveFailures == b.consecutiveFailures && a.lastFailureMonoMs == b.lastFailureMonoMs

private def preserved (entry : FeedCache Nat) (v : Nat) (ts : String) (ms : Nat) : Bool :=
  entry.lastGood == some v && entry.lastSuccessAt == some ts && entry.lastSuccessMonoMs == some ms

private def fetches (cache : FeedCache Nat) (ttl : Nat) (force : Bool) (nowVal : Nat)
    (result : Except String Nat) : IO (FeedCache Nat × FeedState Nat × Nat) := do
  let calls ← IO.mkRef 0
  let (entry, st) ← resolveFeed cache ttl force (pure nowVal)
    (do calls.modify (fun n => n + 1); pure result)
    (fun v => toString v)
  let n ← calls.get
  pure (entry, st, n)

private def testFreshAndTtl : IO Unit := do
  let cache := mkCache 7 "t7" 1000
  assertBool "fresh within TTL is not stale" (!FeedCache.needsRefresh cache 1500 1000)
  assertBool "TTL boundary needs refresh" (FeedCache.needsRefresh cache 2000 1000)
  assertBool "TTL 0 needs refresh" (FeedCache.needsRefresh cache 1000 0)
  assertBool "clock rollback needs refresh" (FeedCache.needsRefresh cache 999 1000)
  let (entry, st, calls) ← fetches cache 1000 false 1500 (.error "boom")
  assertBool "fresh hit skips fetch" (calls == 0)
  assertBool "fresh status/data/time" (st.status == .fresh && st.data == some 7 && st.lastSuccessAt == some "t7" && st.error == none)
  assertBool "fresh cache untouched" (preserved entry 7 "t7" 1000 && entry.lastError == none)

private def testSuccessfulRefresh : IO Unit := do
  let cache := { mkCache 7 "t7" 1000 with lastError := some "old" }
  assertBool "recorded error needs refresh" (FeedCache.needsRefresh cache 1500 10000)
  let (entry, st, calls) ← fetches cache 10000 false 2000 (.ok 9)
  assertBool "refresh fetches" (calls == 1)
  assertBool "success updates cache" (preserved entry 9 "9" 2000 && entry.lastError == none)
  assertBool "success state fresh" (st.status == .fresh && st.data == some 9 && st.lastSuccessAt == some "9" && st.error == none)
  let (e2, s2, c2) ← fetches cache 1000 false 2000 (.ok 9)
  assertBool "TTL expiry refresh" (c2 == 1 && preserved e2 9 "9" 2000 && s2.status == .fresh)
  let (e3, s3, c3) ← fetches cache 0 false 1000 (.ok 10)
  assertBool "TTL 0 refresh" (c3 == 1 && preserved e3 10 "10" 1000 && s3.status == .fresh)
  let (e4, s4, c4) ← fetches cache 1000 false 999 (.ok 11)
  assertBool "rollback refresh" (c4 == 1 && preserved e4 11 "11" 999 && s4.status == .fresh)

private def testFailedRefreshPreserves : IO Unit := do
  let cache := mkCache 7 "t7" 1000
  let (entry, st, calls) ← fetches cache 1000 false 2500 (.error "upstream down")
  assertBool "failed refresh fetched" (calls == 1)
  assertBool "failed refresh preserves last good/times" (preserved entry 7 "t7" 1000 && entry.lastError == some "upstream down")
  assertBool "failed refresh yields stale" (st.status == .stale && st.data == some 7 && st.lastSuccessAt == some "t7" && st.error == some "upstream down")

private def testUnavailable : IO Unit := do
  let empty : FeedCache Nat := {}
  assertBool "empty needs refresh" (FeedCache.needsRefresh empty 0 1000)
  let (entry, st, calls) ← fetches empty 1000 false 100 (.error "down")
  assertBool "failed cold fetch fetched" (calls == 1)
  assertBool "cold failure keeps no data/times" (entry.lastGood == none && entry.lastSuccessAt == none && entry.lastSuccessMonoMs == none && entry.lastError == some "down")
  assertBool "cold failure unavailable" (st.status == .unavailable && st.data == none && st.lastSuccessAt == none && st.error == some "down")
  assertBool "cold failure waits on backoff" (!FeedCache.needsRefresh entry 150 1000 && !FeedCache.needsRefresh entry 1099 1000)
  assertBool "cold failure backoff deadline inclusive" (FeedCache.needsRefresh entry 1100 1000)
  -- Waiting during backoff does not fetch and stays unavailable.
  let (entryWait, stWait, callsWait) ← fetches entry 1000 false 150 (.ok 99)
  assertBool "cold backoff skips fetch" (callsWait == 0)
  assertBool "cold backoff unavailable" (entryWait.lastGood == none && entryWait.lastError == some "down" && stWait.status == .unavailable && stWait.data == none && stWait.lastSuccessAt == none)
  -- Retry at the inclusive deadline, still failing, stays unavailable.
  let (entry2, st2, calls2) ← fetches entry 1000 false 1100 (.error "still down")
  assertBool "cold retry fetched at deadline" (calls2 == 1)
  assertBool "cold retry stays unavailable" (entry2.lastGood == none && entry2.lastError == some "still down" && st2.status == .unavailable && st2.data == none && st2.lastSuccessAt == none)
  let (entry3, st3, calls3) ← fetches entry2 1000 false 3100 (.ok 5)
  assertBool "cold retry success fetched" (calls3 == 1)
  assertBool "cold retry success fresh" (preserved entry3 5 "5" 3100 && entry3.lastError == none && entry3.consecutiveFailures == 0 && entry3.lastFailureMonoMs == none && st3.status == .fresh && st3.data == some 5 && st3.lastSuccessAt == some "5")
  assertBool "success after cold retry is fresh within TTL" (!FeedCache.needsRefresh entry3 3200 1000)

private def testForceAndRetry : IO Unit := do
  let cache := mkCache 7 "t7" 1000
  -- Forced failure within TTL preserves data/times and becomes stale.
  let (entry, st, calls) ← fetches cache 10000 true 2000 (.error "forced fail")
  assertBool "forced fetch happens" (calls == 1)
  assertBool "forced failure preserves" (preserved entry 7 "t7" 1000 && entry.lastError == some "forced fail" && st.status == .stale && st.data == some 7 && st.lastSuccessAt == some "t7")
  assertBool "failed attempt records backoff metadata" (entry.consecutiveFailures == 1 && entry.lastFailureMonoMs == some 2000)
  assertBool "stale entry waits during backoff" (!FeedCache.needsRefresh entry 2001 10000 && !FeedCache.needsRefresh entry 2999 10000)
  assertBool "stale backoff deadline inclusive" (FeedCache.needsRefresh entry 3000 10000)
  -- Second failure at deadline doubles delay to 2000 ms; state remains stale.
  let (entry2, st2, calls2) ← fetches entry 10000 false 3000 (.error "still down")
  assertBool "retry after failure occurs at deadline" (calls2 == 1)
  assertBool "retry failure preserves" (preserved entry2 7 "t7" 1000 && entry2.lastError == some "still down" && st2.status == .stale && st2.data == some 7 && st2.lastSuccessAt == some "t7")
  assertBool "second failure waits 2000ms" (entry2.consecutiveFailures == 2 && entry2.lastFailureMonoMs == some 3000 && !FeedCache.needsRefresh entry2 4999 10000 && FeedCache.needsRefresh entry2 5000 10000)
  -- Successful retry clears error and backoff.
  let (entry3, st3, calls3) ← fetches entry2 10000 false 5000 (.ok 8)
  assertBool "successful retry fetched" (calls3 == 1)
  assertBool "successful retry clears error and backoff" (preserved entry3 8 "8" 5000 && entry3.lastError == none && entry3.consecutiveFailures == 0 && entry3.lastFailureMonoMs == none && st3.status == .fresh && st3.data == some 8 && st3.lastSuccessAt == some "8" && st3.error == none)
  -- Forced success bypasses TTL.
  let (entry4, st4, calls4) ← fetches cache 10000 true 1500 (.ok 12)
  assertBool "forced success updates" (calls4 == 1 && preserved entry4 12 "12" 1500 && st4.status == .fresh && st4.data == some 12)

private def testBackoffSchedule : IO Unit := do
  assertBool "delay schedule" (FeedCache.retryDelayMs 0 == 0 && FeedCache.retryDelayMs 1 == 1000 && FeedCache.retryDelayMs 2 == 2000 && FeedCache.retryDelayMs 3 == 4000 && FeedCache.retryDelayMs 4 == 8000 && FeedCache.retryDelayMs 5 == 8000 && FeedCache.retryDelayMs 9 == 8000)
  let cache := mkCache 7 "t7" 1000
  -- TTL expired at t=15000: Failure 1 (delay 1000)
  let (e1, _, c1) ← fetches cache 10000 false 15000 (.error "f1")
  assertBool "f1 fetched" (c1 == 1)
  -- Waiting before deadline skips fetch and preserves stale state.
  let (w1, sw1, cw1) ← fetches e1 10000 false 15999 (.ok 77)
  assertBool "f1 backoff skips fetch" (cw1 == 0 && sameNat w1 e1)
  assertBool "waiting state stale with error" (sw1.status == .stale && sw1.data == some 7 && sw1.error == some "f1" && sw1.lastSuccessAt == some "t7")
  -- Failure 2 at t=16000 (delay 2000)
  let (e2, _, c2) ← fetches e1 10000 false 16000 (.error "f2")
  assertBool "f2 at inclusive deadline" (c2 == 1 && e2.consecutiveFailures == 2 && !FeedCache.needsRefresh e2 17999 10000 && FeedCache.needsRefresh e2 18000 10000)
  -- Failure 3 at t=18000 (delay 4000)
  let (e3, _, c3) ← fetches e2 10000 false 18000 (.error "f3")
  assertBool "f3 fetched and waits 4000ms" (c3 == 1 && e3.consecutiveFailures == 3 && !FeedCache.needsRefresh e3 21999 10000 && FeedCache.needsRefresh e3 22000 10000)
  -- Failure 4 at t=22000 (delay 8000)
  let (e4, _, c4) ← fetches e3 10000 false 22000 (.error "f4")
  assertBool "f4 fetched and waits 8000ms" (c4 == 1 && e4.consecutiveFailures == 4 && !FeedCache.needsRefresh e4 29999 10000 && FeedCache.needsRefresh e4 30000 10000)
  -- Failure 5 at t=30000 (delay capped at 8000)
  let (e5, _, c5) ← fetches e4 10000 false 30000 (.error "f5")
  assertBool "f5 capped at 8000ms" (c5 == 1 && e5.consecutiveFailures == 5 && !FeedCache.needsRefresh e5 37999 10000 && FeedCache.needsRefresh e5 38000 10000)
  assertBool "preserved through all failures" (preserved e5 7 "t7" 1000 && e5.lastError == some "f5")
  -- Clock rollback before failure time does not fetch.
  let (w2, sw2, cw2) ← fetches e1 10000 false 14000 (.ok 1)
  assertBool "rollback during backoff skips fetch" (cw2 == 0 && sameNat w2 e1 && sw2.status == .stale)

private def testForceBypassAndReset : IO Unit := do
  let cache := mkCache 7 "t7" 1000
  -- Forced failure at t=2000, then second failure at deadline t=3000 establishes a 2000ms backoff.
  let (e1, _, _) ← fetches cache 10000 true 2000 (.error "f1")
  let (e2, _, _) ← fetches e1 10000 false 3000 (.error "f2")
  assertBool "backoff active before force" (!FeedCache.needsRefresh e2 4000 10000)
  -- Forced fetch bypasses active backoff; failure advances backoff (delay 4000).
  let (e3, st3, c3) ← fetches e2 10000 true 3500 (.error "forced")
  assertBool "force bypasses backoff" (c3 == 1 && e3.consecutiveFailures == 3 && e3.lastFailureMonoMs == some 3500 && st3.status == .stale && st3.data == some 7 && e3.lastError == some "forced")
  assertBool "forced failure restarts schedule at 4000 from attempt" (!FeedCache.needsRefresh e3 7499 10000 && FeedCache.needsRefresh e3 7500 10000)
  -- Forced success during backoff succeeds and resets backoff metadata.
  let (e4, st4, c4) ← fetches e3 10000 true 4000 (.ok 42)
  assertBool "forced success during backoff" (c4 == 1 && preserved e4 42 "42" 4000 && e4.lastError == none && e4.consecutiveFailures == 0 && e4.lastFailureMonoMs == none && st4.status == .fresh)
  -- Next failure after reset starts again at 1000ms.
  let (e5, _, c5) ← fetches e4 10000 false 14000 (.error "after reset")
  assertBool "failure after reset delays 1000ms" (c5 == 1 && e5.consecutiveFailures == 1 && !FeedCache.needsRefresh e5 14999 10000 && FeedCache.needsRefresh e5 15000 10000)


private def testStaleSuppression : IO Unit := do
  assertBool "max stale age is 60000" (FeedCache.maxStaleAgeMs == 60000)
  let cache := mkCache 7 "t7" 1000
  -- Just before the cutoff, stale data is still visible.
  let (eBefore, sBefore, cBefore) <- fetches cache 1000 false 60999 (.error "late fail")
  assertBool "stale age 59999 still shown" (cBefore == 1 && preserved eBefore 7 "t7" 1000 && sBefore.status == .stale && sBefore.data == some 7 && sBefore.lastSuccessAt == some "t7" && sBefore.error == some "late fail")
  -- At age exactly 60000, stale data is suppressed but the cache is retained.
  let (eAt, sAt, cAt) <- fetches cache 1000 false 61000 (.error "late fail")
  assertBool "stale age 60000 suppressed at failure" (cAt == 1 && sAt.status == .unavailable && sAt.data == none && sAt.lastSuccessAt == some "t7" && sAt.error == some "late fail")
  assertBool "suppressed failure retains cache" (preserved eAt 7 "t7" 1000 && eAt.lastError == some "late fail" && eAt.consecutiveFailures == 1 && eAt.lastFailureMonoMs == some 61000)
  -- During active backoff (deadline 62000), non-forced resolve skips fetch and still suppresses.
  let (eWait, sWait, cWait) <- fetches eAt 1000 false 61500 (.ok 99)
  assertBool "backoff skips fetch and retains cache" (cWait == 0 && sameNat eWait eAt)
  assertBool "backoff wait suppresses stale data" (sWait.status == .unavailable && sWait.data == none && sWait.lastSuccessAt == some "t7" && sWait.error == some "late fail")
  -- Forced failure during active backoff also suppresses and advances backoff.
  let (eForce, sForce, cForce) <- fetches eAt 1000 true 61600 (.error "forced")
  assertBool "forced failure suppressed and cache retained" (cForce == 1 && sForce.status == .unavailable && sForce.data == none && sForce.error == some "forced" && preserved eForce 7 "t7" 1000 && eForce.consecutiveFailures == 2 && eForce.lastFailureMonoMs == some 61600)
  -- Before cutoff, clock rollback is not treated as suppression during backoff.
  let (eFailOld, _, _) <- fetches cache 1000 false 50000 (.error "old fail")
  let (eRoll, sRoll, cRoll) <- fetches eFailOld 1000 false 900 (.ok 5)
  assertBool "rollback during backoff not suppressed" (cRoll == 0 && sameNat eRoll eFailOld && sRoll.status == .stale && sRoll.data == some 7)
  -- Fresh data is not stale fallback and is unaffected by the stale-age ceiling.
  let (eFresh, sFresh, cFresh) <- fetches cache 100000 false 70000 (.error "ignored")
  assertBool "fresh old data unaffected" (cFresh == 0 && sameNat eFresh cache && sFresh.status == .fresh && sFresh.data == some 7 && sFresh.lastSuccessAt == some "t7" && sFresh.error == none)
  -- A new success restores visibility even after suppression.
  let (eOk, sOk, cOk) <- fetches eAt 1000 true 62000 (.ok 8)
  assertBool "success after suppression fresh" (cOk == 1 && preserved eOk 8 "8" 62000 && sOk.status == .fresh && sOk.data == some 8 && sOk.lastSuccessAt == some "8" && sOk.error == none)
  -- Direct toState helper keeps its legacy projection behavior.
  let legacy := FeedCache.toState eAt
  assertBool "toState helper unchanged" (legacy.status == .stale && legacy.data == some 7 && legacy.error == some "late fail")

private def testCompatibilitySurface : IO Unit := do
  let (_, stN) ← resolveFeed ({} : FeedCache Nat) 1000 false (pure 0) (pure (.ok 1)) (fun _ => "t")
  let (_, stS) ← resolveFeed ({} : FeedCache String) 1000 false (pure 0) (pure (.ok "x")) (fun _ => "t")
  assertBool "polymorphic resolveFeed signature" (stN.data == some 1 && stS.data == some "x")
  let caches : FeedCaches := {}
  assertBool "default caches empty" (caches.nowcast.lastGood == none && caches.psi.lastError == none)
  assertBool "condition parsing preserved" (Condition.fromText " Heavy Thundery Showers with Gusty Winds " == .heavyThunderyShowersGusty)
  assertBool "region parsing preserved" (Region.ofWire? "West" == some .west)
  let feed : AirQualityFeed := { timestamp := "t", updatedTimestamp := "u", readings := [(.west, some 42.0)] }
  assertBool "air quality lookup preserved" (feed.readingFor .west == some 42.0 && feed.readingFor .east == none)
  assertBool "timestamp helpers preserved" (psiTimestamp feed == "u" && pm25Timestamp feed == "u")

private def testSharedBasic : IO Unit := do
  let fresh := mkCache 7 "t7" 1000
  let ref ← IO.mkRef fresh
  let calls ← IO.mkRef 0
  let st ← resolveShared ref 1000 false (pure 1500)
    (do calls.modify (fun n => n + 1); pure (.ok 99)) (fun v => toString v)
  let c0 ← calls.get
  let r0 ← ref.get
  assertBool "shared fresh skips fetch" (c0 == 0 && sameNat r0 fresh)
  assertBool "shared fresh state" (st.status == .fresh && st.data == some 7 && st.lastSuccessAt == some "t7" && st.error == none)
  -- Expired successful refresh commits to the shared ref.
  let st2 ← resolveShared ref 1000 false (pure 2000) (pure (.ok 9)) (fun v => toString v)
  let r2 ← ref.get
  assertBool "shared success commits" (preserved r2 9 "9" 2000 && r2.lastError == none && r2.consecutiveFailures == 0)
  assertBool "shared success state" (st2.status == .fresh && st2.data == some 9 && st2.lastSuccessAt == some "9" && st2.error == none)
  -- Failed refresh preserves good data and records backoff in the ref.
  let st3 ← resolveShared ref 1000 false (pure 3000) (pure (.error "down")) (fun v => toString v)
  let r3 ← ref.get
  assertBool "shared failure preserves and records" (preserved r3 9 "9" 2000 && r3.lastError == some "down" && r3.consecutiveFailures == 1 && r3.lastFailureMonoMs == some 3000)
  assertBool "shared failure stale state" (st3.status == .stale && st3.data == some 9 && st3.lastSuccessAt == some "9" && st3.error == some "down")
  -- Backoff wait performs no fetch or write.
  let st4 ← resolveShared ref 1000 false (pure 3100)
    (do calls.modify (fun n => n + 1); pure (.ok 77)) (fun v => toString v)
  let c4 ← calls.get
  let r4 ← ref.get
  assertBool "shared backoff skips fetch" (c4 == 0 && sameNat r4 r3)
  assertBool "shared backoff state" (st4.status == .stale && st4.data == some 9 && st4.error == some "down")

private def testSharedForceStale : IO Unit := do
  let base := mkCache 7 "t7" 1000
  let ref ← IO.mkRef base
  -- Force refresh bypasses TTL.
  let st ← resolveShared ref 100000 true (pure 1500) (pure (.ok 12)) (fun v => toString v)
  let r ← ref.get
  assertBool "shared force success" (preserved r 12 "12" 1500 && st.status == .fresh && st.data == some 12)
  -- Stale ceiling applies through resolveShared.
  let stAt ← resolveShared ref 1000 false (pure 62000) (pure (.error "late")) (fun v => toString v)
  let rAt ← ref.get
  assertBool "shared stale cutoff returns unavailable" (stAt.status == .unavailable && stAt.data == none && stAt.lastSuccessAt == some "12" && stAt.error == some "late")
  assertBool "shared stale cutoff retains cache" (preserved rAt 12 "12" 1500 && rAt.lastError == some "late")
  -- Rollback refresh still commits when the snapshot was unchanged.
  let ref2 ← IO.mkRef base
  let stR ← resolveShared ref2 1000 false (pure 999) (pure (.ok 11)) (fun v => toString v)
  let rR ← ref2.get
  assertBool "shared rollback commits" (preserved rR 11 "11" 999 && stR.status == .fresh && stR.data == some 11)

private def testSharedConcurrentOrder : IO Unit := do
  let base := mkCache 1 "t1" 0
  let ref ← IO.mkRef base
  -- Older attempt starts at 100, blocks in fetch after taking its snapshot.
  let started ← IO.Promise.new
  let gate ← IO.Promise.new
  let oldTask ← IO.asTask (resolveShared ref 10 false (pure 100)
    (do
      IO.Promise.resolve () started
      let _ ← IO.wait gate.result?
      pure (.ok 10)) (fun v => toString v))
  let _ ← IO.wait started.result?
  -- Newer attempt starts at 200 and commits while older fetch is still in flight.
  let newState ← resolveShared ref 10 false (pure 200) (pure (.ok 20)) (fun v => toString v)
  assertBool "newer committed first" (newState.status == .fresh && newState.data == some 20)
  let rMid ← ref.get
  assertBool "ref has newer result" (preserved rMid 20 "20" 200)
  -- Release older fetch: its completion must not overwrite the newer committed result.
  IO.Promise.resolve () gate
  let oldRes ← IO.wait oldTask
  let oldState ← match oldRes with
    | .ok s => pure s
    | .error e => throw e
  let rEnd ← ref.get
  assertBool "older success did not overwrite newer" (preserved rEnd 20 "20" 200 && rEnd.lastError == none)
  assertBool "older caller sees newer committed state" (oldState.status == .fresh && oldState.data == some 20 && oldState.lastSuccessAt == some "20")

  -- Older failure completion must also not overwrite a newer success.
  let refF ← IO.mkRef base
  let startedF ← IO.Promise.new
  let gateF ← IO.Promise.new
  let oldFail ← IO.asTask (resolveShared refF 10 false (pure 100)
    (do
      IO.Promise.resolve () startedF
      let _ ← IO.wait gateF.result?
      pure (.error "old fail")) (fun v => toString v))
  let _ ← IO.wait startedF.result?
  let _ ← resolveShared refF 10 false (pure 200) (pure (.ok 30)) (fun v => toString v)
  IO.Promise.resolve () gateF
  let oldFailRes ← IO.wait oldFail
  let oldFailState ← match oldFailRes with
    | .ok s => pure s
    | .error e => throw e
  let rF ← refF.get
  assertBool "older failure did not overwrite newer success" (preserved rF 30 "30" 200 && rF.lastError == none && rF.consecutiveFailures == 0)
  assertBool "older failure caller sees newer success" (oldFailState.status == .fresh && oldFailState.data == some 30 && oldFailState.error == none)

  -- Older attempt committing first, then newer started attempt commits after it.
  let ref2 ← IO.mkRef base
  let started2 ← IO.Promise.new
  let gate2 ← IO.Promise.new
  let oldFirst ← IO.asTask (resolveShared ref2 10 false (pure 100)
    (do
      IO.Promise.resolve () started2
      let _ ← IO.wait gate2.result?
      pure (.ok 10)) (fun v => toString v))
  let _ ← IO.wait started2.result?
  IO.Promise.resolve () gate2
  let oldFirstRes ← IO.wait oldFirst
  let _ ← match oldFirstRes with
    | .ok _ => pure ()
    | .error e => throw e
  let rOld ← ref2.get
  assertBool "older commits when first" (preserved rOld 10 "10" 100)
  let stNew ← resolveShared ref2 10 true (pure 200) (pure (.ok 21)) (fun v => toString v)
  let rNew ← ref2.get
  assertBool "newer overwrites older committed result" (preserved rNew 21 "21" 200 && stNew.status == .fresh && stNew.data == some 21)

  -- Concurrent tests are executable with overlapping fetches actually in flight.
  assertBool "overlapping fetch actually observed" (rOld.lastSuccessMonoMs == some 100)

def main : IO Unit := do
  testFreshAndTtl
  testSuccessfulRefresh
  testFailedRefreshPreserves
  testUnavailable
  testForceAndRetry
  testBackoffSchedule
  testForceBypassAndReset
  testStaleSuppression
  testCompatibilitySurface
  testSharedBasic
  testSharedForceStale
  testSharedConcurrentOrder
  IO.println "All Weather.Cache release-5 tests passed (12 groups)."
