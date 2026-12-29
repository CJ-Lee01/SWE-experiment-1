import Weather.Cache
set_option maxRecDepth 10000

open Weather

def stamp : String → String
  | "v1" => "t1"
  | "v2" => "t2"
  | "v3" => "t3"
  | _ => "t4"

def check (name : String) (cond : Bool) : IO Unit := do
  if cond then
    IO.println s!"PASS {name}"
  else
    throw (IO.userError s!"FAIL {name}")

def okFetch (calls : IO.Ref Nat) (value : String) : IO (Except String String) := do
  calls.modify (· + 1)
  pure (.ok value)

def failFetch (calls : IO.Ref Nat) (err : String) : IO (Except String String) := do
  calls.modify (· + 1)
  pure (.error err)


def waitTask {α : Type} (t : Task (Except IO.Error α)) : IO α := do
  match ← IO.wait t with
  | .ok value => pure value
  | .error err => throw err

def main : IO Unit := do
  let calls ← IO.mkRef (0 : Nat)
  let nowRef ← IO.mkRef (100 : Nat)

  -- Fresh cache hit: fetch once, reuse within TTL without calling upstream.
  let empty : FeedCache String := {}
  let (c1, s1) ← resolveFeed empty 1000 false nowRef.get (okFetch calls "v1") stamp
  check "initial fetch count" ((← calls.get) == 1)
  check "initial fresh status" (s1.status == .fresh)
  check "initial data" (s1.data == some "v1")
  check "initial lastSuccessAt" (s1.lastSuccessAt == some "t1")
  check "initial error cleared" (s1.error == none)
  check "initial cache lastGood" (c1.lastGood == some "v1")
  check "initial cache mono" (c1.lastSuccessMonoMs == some 100)
  check "initial cache timestamp" (c1.lastSuccessAt == some "t1")

  nowRef.set 1099
  let (c2, s2) ← resolveFeed c1 1000 false nowRef.get (failFetch calls "unused") stamp
  check "within TTL no fetch" ((← calls.get) == 1)
  check "within TTL fresh" (s2.status == .fresh)
  check "within TTL data" (s2.data == some "v1")
  check "within TTL no error" (c2.lastError == none)

  -- TTL expiry with failed refresh: preserve last good value and both times,
  -- report stale and expose the new error.
  nowRef.set 1100
  let (c3, s3) ← resolveFeed c2 1000 false nowRef.get (failFetch calls "boom") stamp
  check "expired failure fetch count" ((← calls.get) == 2)
  check "expired failure stale" (s3.status == .stale)
  check "expired failure data preserved" (s3.data == some "v1")
  check "expired failure state timestamp preserved" (s3.lastSuccessAt == some "t1")
  check "expired failure state error" (s3.error == some "boom")
  check "expired failure cache lastGood preserved" (c3.lastGood == some "v1")
  check "expired failure cache lastSuccessAt preserved" (c3.lastSuccessAt == some "t1")
  check "expired failure cache mono preserved" (c3.lastSuccessMonoMs == some 100)
  check "expired failure cache error recorded" (c3.lastError == some "boom")

  -- After a failed refresh at 1100, backoff delay is 1000ms; retry at 2100
  -- (the backoff boundary is inclusive).
  nowRef.set 2100
  let (c4, s4) ← resolveFeed c3 1000 false nowRef.get (okFetch calls "v2") stamp
  check "retry after failure fetch count" ((← calls.get) == 3)
  check "retry after failure fresh" (s4.status == .fresh)
  check "retry after failure data" (s4.data == some "v2")
  check "retry after failure timestamp" (s4.lastSuccessAt == some "t2")
  check "retry after failure error cleared" (s4.error == none)
  check "retry after failure cache mono" (c4.lastSuccessMonoMs == some 2100)

  -- Forced refresh failure preserves last good and times, reports stale.
  nowRef.set 2200
  let (c5, s5) ← resolveFeed c4 1000 true nowRef.get (failFetch calls "forced-err") stamp
  check "forced failure fetch count" ((← calls.get) == 4)
  check "forced failure stale" (s5.status == .stale)
  check "forced failure data preserved" (s5.data == some "v2")
  check "forced failure state timestamp preserved" (s5.lastSuccessAt == some "t2")
  check "forced failure state error" (s5.error == some "forced-err")
  check "forced failure cache lastGood preserved" (c5.lastGood == some "v2")
  check "forced failure cache lastSuccessAt preserved" (c5.lastSuccessAt == some "t2")
  check "forced failure cache mono preserved" (c5.lastSuccessMonoMs == some 2100)
  check "forced failure cache error" (c5.lastError == some "forced-err")

  -- Failed refresh with no prior success: unavailable with no data/timestamp.
  nowRef.set 50
  let (c6, s6) ← resolveFeed empty 1000 false nowRef.get (failFetch calls "down") stamp
  check "empty failure fetch count" ((← calls.get) == 5)
  check "empty failure unavailable" (s6.status == .unavailable)
  check "empty failure no data" (s6.data == none)
  check "empty failure no timestamp" (s6.lastSuccessAt == none)
  check "empty failure error" (s6.error == some "down")
  check "empty failure cache no good" (c6.lastGood == none)
  check "empty failure cache no timestamp" (c6.lastSuccessAt == none)
  check "empty failure cache no mono" (c6.lastSuccessMonoMs == none)
  check "empty failure cache error" (c6.lastError == some "down")

  -- Recovery from unavailable clears the error (after 1000ms backoff from failure at 50).
  nowRef.set 1060
  let (c7, s7) ← resolveFeed c6 1000 false nowRef.get (okFetch calls "v3") stamp
  check "recovery fetch count" ((← calls.get) == 6)
  check "recovery fresh" (s7.status == .fresh)
  check "recovery data" (s7.data == some "v3")
  check "recovery timestamp" (s7.lastSuccessAt == some "t3")
  check "recovery no error" (s7.error == none)
  check "recovery cache mono" (c7.lastSuccessMonoMs == some 1060)

  -- Clock regression (now earlier than recorded success) forces a refresh.
  nowRef.set 1059
  let (_, s8) ← resolveFeed c7 1000 false nowRef.get (okFetch calls "v4") stamp
  check "clock rollback fetch count" ((← calls.get) == 7)
  check "clock rollback refreshed" (s8.data == some "v4")

  -- Release 2: retry immediately after ANY failure, even within TTL.
  -- Case 1: forced refresh failure followed by a normal request inside TTL.
  let calls2 ← IO.mkRef (0 : Nat)
  let now2 ← IO.mkRef (100 : Nat)
  let (d1, _) ← resolveFeed empty 1000 false now2.get (okFetch calls2 "v1") stamp
  now2.set 110
  let (d2, sd2) ← resolveFeed d1 1000 true now2.get (failFetch calls2 "forced") stamp
  check "r2 forced failure stale" (sd2.status == .stale)
  check "r2 forced failure count" ((← calls2.get) == 2)
  now2.set 1110
  let (d3, sd3) ← resolveFeed d2 1000 false now2.get (okFetch calls2 "v2") stamp
  check "r2 retry after forced failure within TTL fetched" ((← calls2.get) == 3)
  check "r2 retry after forced failure fresh" (sd3.status == .fresh)
  check "r2 retry after forced failure error cleared" (sd3.error == none)

  -- Case 2: consecutive failures grow backoff and each retry occurs at its deadline.
  now2.set 1120
  let (d4, sd4) ← resolveFeed d3 1000 true now2.get (failFetch calls2 "e1") stamp
  check "r2 consecutive first failure count" ((← calls2.get) == 4)
  check "r2 consecutive first failure stale" (sd4.status == .stale)
  now2.set 3120
  let (d5, sd5) ← resolveFeed d4 1000 false now2.get (failFetch calls2 "e2") stamp
  check "r2 consecutive second failure fetched" ((← calls2.get) == 5)
  check "r2 consecutive second failure stale" (sd5.status == .stale)
  check "r2 consecutive second failure error" (sd5.error == some "e2")
  check "r2 consecutive second failure preserves good" (d5.lastGood == some "v2")
  now2.set 7120
  let (_, sd6) ← resolveFeed d5 1000 false now2.get (okFetch calls2 "v3") stamp
  check "r2 retry after consecutive failures fetched" ((← calls2.get) == 6)
  check "r2 retry after consecutive failures fresh" (sd6.status == .fresh)
  check "r2 retry after consecutive failures data" (sd6.data == some "v3")
  check "r2 retry after consecutive failures cleared" (sd6.error == none)

  -- Release 3: exponential backoff from failed attempt, 1000 doubling to 8000,
  -- inclusive deadline, force bypass, success resets, applies even when empty.
  let calls3 ← IO.mkRef (0 : Nat)
  let now3 ← IO.mkRef (0 : Nat)
  let (e0, _) ← resolveFeed empty 1000 false now3.get (okFetch calls3 "v1") stamp
  check "r3 baseline fetch count" ((← calls3.get) == 1)

  -- First failure at 0 => 1000ms delay (inclusive).
  let (e1, se1) ← resolveFeed e0 1000 true now3.get (failFetch calls3 "e1") stamp
  check "r3 first failure count" ((← calls3.get) == 2)
  check "r3 first failure stale" (se1.status == .stale)
  check "r3 first failure preserves data" (se1.data == some "v1")
  now3.set 999
  let (e1b, se1b) ← resolveFeed e1 1000 false now3.get (okFetch calls3 "no") stamp
  check "r3 before first deadline no fetch" ((← calls3.get) == 2)
  check "r3 before first deadline stale" (se1b.status == .stale)
  check "r3 before first deadline preserves error" (se1b.error == some "e1")
  now3.set 1000
  let (e1c, se1c) ← resolveFeed e1 1000 false now3.get (okFetch calls3 "no2") stamp
  check "r3 inclusive first deadline fetches" ((← calls3.get) == 3)
  check "r3 inclusive deadline fresh" (se1c.status == .fresh)

  -- Success reset: fail again should start at 1000ms not 2000ms.
  let (e2, _) ← resolveFeed e1c 1000 true now3.get (failFetch calls3 "e2") stamp
  check "r3 reset failure count" ((← calls3.get) == 4)
  now3.set 2000
  let (e2b, _) ← resolveFeed e2 1000 false now3.get (failFetch calls3 "e3") stamp
  check "r3 reset backoff 1000 inclusive fetches" ((← calls3.get) == 5)

  -- Second consecutive failure at 2000 => 2000ms delay.
  now3.set 3999
  let (e3a, se3a) ← resolveFeed e2b 1000 false now3.get (okFetch calls3 "no3") stamp
  check "r3 second backoff before deadline no fetch" ((← calls3.get) == 5)
  now3.set 4000
  let (e3, _) ← resolveFeed e2b 1000 false now3.get (failFetch calls3 "e4") stamp
  check "r3 second backoff inclusive fetches" ((← calls3.get) == 6)

  -- Third consecutive failure at 4000 => 4000ms delay.
  now3.set 7999
  let (e4a, _) ← resolveFeed e3 1000 false now3.get (okFetch calls3 "no4") stamp
  check "r3 third backoff before deadline no fetch" ((← calls3.get) == 6)
  now3.set 8000
  let (e4, _) ← resolveFeed e3 1000 false now3.get (failFetch calls3 "e5") stamp
  check "r3 third backoff inclusive fetches" ((← calls3.get) == 7)

  -- Fourth consecutive failure at 8000 => 8000ms cap.
  now3.set 15999
  let (e5a, _) ← resolveFeed e4 1000 false now3.get (okFetch calls3 "no5") stamp
  check "r3 cap before deadline no fetch" ((← calls3.get) == 7)
  now3.set 16000
  let (e5, _) ← resolveFeed e4 1000 false now3.get (failFetch calls3 "e6") stamp
  check "r3 cap inclusive fetches" ((← calls3.get) == 8)

  -- Fifth failure at 16000 stays capped at 8000ms.
  now3.set 23999
  let (e6a, _) ← resolveFeed e5 1000 false now3.get (okFetch calls3 "no6") stamp
  check "r3 cap stays before deadline no fetch" ((← calls3.get) == 8)
  now3.set 24000
  let (e6, se6) ← resolveFeed e5 1000 false now3.get (okFetch calls3 "v2") stamp
  check "r3 cap stays inclusive fetches" ((← calls3.get) == 9)
  check "r3 success fresh" (se6.status == .fresh)
  check "r3 success clears error" (se6.error == none)
  check "r3 success clears failure count" (e6.failureCount == 0)
  check "r3 success clears failure time" (e6.lastFailureMonoMs == none)

  -- Force bypasses backoff.
  let (f1, _) ← resolveFeed e6 1000 true (pure 0) (failFetch calls3 "forced-e") stamp
  check "r3 force failure count" ((← calls3.get) == 10)
  let (f1b, _) ← resolveFeed f1 1000 false (pure 500) (okFetch calls3 "no7") stamp
  check "r3 backoff active after force failure" ((← calls3.get) == 10)
  let (f1c, sf1c) ← resolveFeed f1 1000 true (pure 500) (okFetch calls3 "no7") stamp
  check "r3 force bypasses backoff" ((← calls3.get) == 11)
  check "r3 force success fresh" (sf1c.status == .fresh)

  -- Backoff applies even when cache is empty (no prior good value).
  let callsE ← IO.mkRef (0 : Nat)
  let nowE ← IO.mkRef (100 : Nat)
  let (g1, sg1) ← resolveFeed empty 1000 false nowE.get (failFetch callsE "empty-err") stamp
  check "r3 empty failure fetch count" ((← callsE.get) == 1)
  check "r3 empty failure unavailable" (sg1.status == .unavailable)
  check "r3 empty failure error" (sg1.error == some "empty-err")
  nowE.set 1099
  let (g2, sg2) ← resolveFeed g1 1000 false nowE.get (okFetch callsE "no8") stamp
  check "r3 empty backoff before deadline no fetch" ((← callsE.get) == 1)
  check "r3 empty still unavailable" (sg2.status == .unavailable)
  nowE.set 1100
  let (g3, sg3) ← resolveFeed g1 1000 false nowE.get (okFetch callsE "v4") stamp
  check "r3 empty backoff inclusive fetches" ((← callsE.get) == 2)
  check "r3 empty success fresh" (sg3.status == .fresh)
  check "r3 empty success data" (sg3.data == some "v4")
  check "r3 empty success clears error" (sg3.error == none)
  check "r3 empty success resets state" (g3.failureCount == 0 && g3.lastFailureMonoMs == none)

  -- Clock regression during backoff still forces refresh (prior requirement).
  let (h1, _) ← resolveFeed g3 1000 true (pure 5000) (failFetch callsE "clock-e") stamp
  check "r3 clock failure count" ((← callsE.get) == 3)
  let (_, sh2) ← resolveFeed h1 1000 false (pure 4000) (okFetch callsE "v5") stamp
  let nE ← callsE.get
  check "r3 clock regression during backoff fetches" (nE == 4)
  check "r3 clock regression succeeds" (sh2.status == .fresh)

  -- Release 4: suppress stale data at age >= 60000ms (inclusive), returning
  -- unavailable while retaining the cache, including during backoff.
  let calls4 ← IO.mkRef (0 : Nat)
  let now4 ← IO.mkRef (0 : Nat)
  let (j0, _) ← resolveFeed empty 1000 false now4.get (okFetch calls4 "v1") stamp
  check "r4 baseline fetch count" ((← calls4.get) == 1)
  now4.set 100
  let (j1, sj1) ← resolveFeed j0 1000 true now4.get (failFetch calls4 "e1") stamp
  check "r4 initial failure stale" (sj1.status == .stale && sj1.data == some "v1")

  -- At age 59999ms stale data is still served.
  now4.set 59999
  let (j2, sj2) ← resolveFeed j1 1000 false now4.get (failFetch calls4 "e2") stamp
  check "r4 age 59999 fetched" ((← calls4.get) == 3)
  check "r4 age 59999 stale" (sj2.status == .stale)
  check "r4 age 59999 data" (sj2.data == some "v1")
  check "r4 age 59999 error" (sj2.error == some "e2")

  -- At age exactly 60000ms stale data is suppressed; backoff active so no fetch.
  now4.set 60000
  let (j3, sj3) ← resolveFeed j2 1000 false now4.get (failFetch calls4 "unused") stamp
  check "r4 age 60000 backoff no fetch" ((← calls4.get) == 3)
  check "r4 age 60000 unavailable" (sj3.status == .unavailable)
  check "r4 age 60000 no data" (sj3.data == none)
  check "r4 age 60000 error kept" (sj3.error == some "e2")
  check "r4 age 60000 cache lastGood retained" (j3.lastGood == some "v1")
  check "r4 age 60000 cache success mono retained" (j3.lastSuccessMonoMs == some 0)
  check "r4 age 60000 cache error retained" (j3.lastError == some "e2")

  -- Later during the same backoff window the data stays suppressed.
  now4.set 60001
  let (j4, sj4) ← resolveFeed j3 1000 false now4.get (failFetch calls4 "unused2") stamp
  check "r4 age 60001 backoff no fetch" ((← calls4.get) == 3)
  check "r4 age 60001 unavailable" (sj4.status == .unavailable && sj4.data == none)
  check "r4 age 60001 cache retained" (j4.lastGood == some "v1")

  -- A later successful refresh restores fresh data and clears suppression.
  now4.set 61999
  let (j5, sj5) ← resolveFeed j4 1000 false now4.get (okFetch calls4 "v2") stamp
  check "r4 recovery fetched" ((← calls4.get) == 4)
  check "r4 recovery fresh" (sj5.status == .fresh && sj5.data == some "v2")
  check "r4 recovery timestamp" (sj5.lastSuccessAt == some "t2")
  check "r4 recovery error cleared" (sj5.error == none && j5.lastError == none)

  -- Fresh data within TTL is not suppressed merely by age (prior TTL rule).
  let calls4b ← IO.mkRef (0 : Nat)
  let (k0, _) ← resolveFeed empty 100000 false (pure 0) (okFetch calls4b "v1") stamp
  let (_, sk1) ← resolveFeed k0 100000 false (pure 60000) (okFetch calls4b "unused3") stamp
  check "r4 fresh within TTL no fetch at age 60000" ((← calls4b.get) == 1)
  check "r4 fresh within TTL remains fresh" (sk1.status == .fresh && sk1.data == some "v1")

  -- Case 5: shared entry point preserves TTL, force, stale age, backoff, and recovery.
  let sharedRef ← IO.mkRef ({} : FeedCache String)
  let sharedCalls ← IO.mkRef (0 : Nat)
  let sharedNow ← IO.mkRef (0 : Nat)
  let ss0 ← resolveShared sharedRef 1000 false sharedNow.get (okFetch sharedCalls "v1") stamp
  check "shared initial fresh" (ss0.status == .fresh && ss0.data == some "v1" && ss0.lastSuccessAt == some "t1")
  check "shared initial fetch count" ((← sharedCalls.get) == 1)
  sharedNow.set 500
  let ss1 ← resolveShared sharedRef 1000 false sharedNow.get (okFetch sharedCalls "unused") stamp
  check "shared TTL hit no fetch" ((← sharedCalls.get) == 1)
  check "shared TTL hit fresh" (ss1.status == .fresh && ss1.data == some "v1")
  sharedNow.set 1000
  let ss2 ← resolveShared sharedRef 1000 false sharedNow.get (failFetch sharedCalls "shared-err") stamp
  check "shared TTL expiry fetches" ((← sharedCalls.get) == 2)
  check "shared failed refresh stale" (ss2.status == .stale && ss2.data == some "v1" && ss2.error == some "shared-err")
  sharedNow.set 1500
  let ss3 ← resolveShared sharedRef 1000 false sharedNow.get (okFetch sharedCalls "unused2") stamp
  check "shared backoff suppresses fetch" ((← sharedCalls.get) == 2)
  check "shared backoff keeps stale" (ss3.status == .stale && ss3.error == some "shared-err")
  sharedNow.set 2000
  let ss4 ← resolveShared sharedRef 1000 false sharedNow.get (okFetch sharedCalls "v2") stamp
  check "shared backoff deadline fetches" ((← sharedCalls.get) == 3)
  check "shared recovery fresh" (ss4.status == .fresh && ss4.data == some "v2" && ss4.error == none)
  sharedNow.set 2010
  let ss5 ← resolveShared sharedRef 1000 true sharedNow.get (failFetch sharedCalls "forced") stamp
  check "shared forced failure fetches" ((← sharedCalls.get) == 4)
  check "shared forced failure stale" (ss5.status == .stale && ss5.data == some "v2" && ss5.error == some "forced")
  sharedNow.set 62000
  let ss6 ← resolveShared sharedRef 1000 false sharedNow.get (failFetch sharedCalls "old-err") stamp
  check "shared stale age expiry fetches" ((← sharedCalls.get) == 5)
  check "shared stale age suppresses data" (ss6.status == .unavailable && ss6.data == none && ss6.error == some "old-err")
  let sharedCache6 ← sharedRef.get
  check "shared stale keeps cached value" (sharedCache6.lastGood == some "v2" && sharedCache6.lastSuccessMonoMs == some 2000)
  sharedNow.set 62001
  let ss7 ← resolveShared sharedRef 1000 false sharedNow.get (okFetch sharedCalls "unused3") stamp
  check "shared backoff after stale expiry no fetch" ((← sharedCalls.get) == 5)
  check "shared stale remains suppressed" (ss7.status == .unavailable && ss7.data == none)
  sharedNow.set 64000
  let ss8 ← resolveShared sharedRef 1000 false sharedNow.get (okFetch sharedCalls "v3") stamp
  check "shared recovery after suppression fetches" ((← sharedCalls.get) == 6)
  check "shared recovery after suppression fresh" (ss8.status == .fresh && ss8.data == some "v3" && ss8.error == none && ss8.lastSuccessAt == some "t3")

  -- Case 6: overlapping shared requests are allowed and ordered by start sequence.
  let overlapRef ← IO.mkRef ({} : FeedCache String)
  let overlapCalls ← IO.mkRef (0 : Nat)
  let startedOld ← IO.Promise.new
  let releaseOld ← IO.Promise.new
  let oldTask ← IO.asTask do
    resolveShared overlapRef 1000 true (pure 100) (do
      overlapCalls.modify (· + 1)
      startedOld.resolve ()
      let _ ← IO.wait releaseOld.result?
      pure (.ok "v1")) stamp
  let _ ← IO.wait startedOld.result?
  let startedNew ← IO.Promise.new
  let releaseNew ← IO.Promise.new
  let newTask ← IO.asTask do
    resolveShared overlapRef 1000 true (pure 200) (do
      overlapCalls.modify (· + 1)
      startedNew.resolve ()
      let _ ← IO.wait releaseNew.result?
      pure (.ok "v2")) stamp
  let _ ← IO.wait startedNew.result?
  check "shared overlapping fetches both started" ((← overlapCalls.get) == 2)
  releaseNew.resolve ()
  let newState ← waitTask newTask
  check "shared newer request commits first" (newState.status == .fresh && newState.data == some "v2" && newState.lastSuccessAt == some "t2")
  releaseOld.resolve ()
  let oldState ← waitTask oldTask
  let overlapCache ← overlapRef.get
  check "shared late older request discarded" (overlapCache.lastGood == some "v2" && overlapCache.lastSuccessAt == some "t2" && overlapCache.lastSuccessMonoMs == some 200)
  check "shared late older returns current" (oldState.status == .fresh && oldState.data == some "v2" && oldState.lastSuccessAt == some "t2")

  -- Case 7: a newer committed failure also protects against a late older success.
  let failureRef ← IO.mkRef ({} : FeedCache String)
  let startedOldFail ← IO.Promise.new
  let releaseOldFail ← IO.Promise.new
  let oldSuccessTask ← IO.asTask do
    resolveShared failureRef 1000 true (pure 100) (do
      startedOldFail.resolve ()
      let _ ← IO.wait releaseOldFail.result?
      pure (.ok "v1")) stamp
  let _ ← IO.wait startedOldFail.result?
  let newFailureState ← resolveShared failureRef 1000 true (pure 200) (pure (.error "new-err")) stamp
  check "shared newer failure committed" (newFailureState.status == .unavailable && newFailureState.error == some "new-err")
  releaseOldFail.resolve ()
  let oldSuccessState ← waitTask oldSuccessTask
  let failureCache ← failureRef.get
  check "shared late success does not overwrite failure" (failureCache.lastGood == none && failureCache.lastError == some "new-err" && failureCache.lastSuccessMonoMs == none)
  check "shared late success returns current failure" (oldSuccessState.status == .unavailable && oldSuccessState.error == some "new-err")

  -- Case 8: older commit followed by newer late completion ends with newer value.
  let orderRef ← IO.mkRef ({} : FeedCache String)
  let _ ← resolveShared orderRef 1000 true (pure 100) (pure (.ok "v1")) stamp
  let startedLater ← IO.Promise.new
  let releaseLater ← IO.Promise.new
  let laterTask ← IO.asTask do
    resolveShared orderRef 1000 true (pure 200) (do
      startedLater.resolve ()
      let _ ← IO.wait releaseLater.result?
      pure (.ok "v2")) stamp
  let _ ← IO.wait startedLater.result?
  releaseLater.resolve ()
  let laterState ← waitTask laterTask
  let orderCache ← orderRef.get
  check "shared newer finishing later wins" (laterState.status == .fresh && laterState.data == some "v2")
  check "shared newer later cache value" (orderCache.lastGood == some "v2" && orderCache.lastSuccessAt == some "t2")

  IO.println "ALL TESTS PASSED"
