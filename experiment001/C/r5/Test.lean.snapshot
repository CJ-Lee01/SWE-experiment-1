import Weather.Cache

set_option maxRecDepth 2000

open Weather

def check (cond : Bool) (msg : String) : IO Unit :=
  if cond then pure () else throw (IO.userError s!"FAIL: {msg}")

def main : IO Unit := do
  let ts : Nat → String := toString
  let base : FeedCache Nat := {}
  let okCache := base.applyResult 1000 (.ok 10) ts

  -- Prior release: pure cache freshness/state properties
  check (!okCache.needsRefresh 1000 1000) "fresh at success time"
  check (!okCache.needsRefresh 1999 1000) "fresh before TTL boundary"
  check (okCache.needsRefresh 2000 1000) "refresh at exact TTL boundary"
  check (okCache.needsRefresh 999 1000) "clock backwards triggers refresh"
  check (okCache.needsRefresh 1000 0) "zero TTL always refreshes"
  check (okCache.failureCount == 0 && okCache.lastFailureMonoMs == none) "success initializes backoff state"

  -- Backoff schedule values: 1000, 2000, 4000, 8000, capped
  check (backoffMs 0 == 1000) "backoff 0 = 1000"
  check (backoffMs 1 == 1000) "backoff 1 = 1000"
  check (backoffMs 2 == 2000) "backoff 2 = 2000"
  check (backoffMs 3 == 4000) "backoff 3 = 4000"
  check (backoffMs 4 == 8000) "backoff 4 = 8000"
  check (backoffMs 5 == 8000) "backoff 5 capped"
  check (backoffMs 20 == 8000) "backoff large capped"

  -- Failure state preservation and stale/unavailable projections
  let failed := okCache.applyResult 2000 (.error "down") ts
  check (failed.lastGood == some 10) "error preserves lastGood"
  check (failed.lastSuccessAt == some "10") "error preserves timestamp"
  check (failed.lastSuccessMonoMs == some 1000) "error preserves success mono"
  check (failed.lastError == some "down") "error records lastError"
  check (failed.failureCount == 1) "error increments failure count"
  check (failed.lastFailureMonoMs == some 2000) "error records failure mono"

  -- Release 3: exponential backoff from failed attempt, inclusive deadline
  check (!failed.needsRefresh 2000 1000) "not immediate at failed attempt"
  check (!failed.needsRefresh 2999 1000) "no retry before 1000ms deadline"
  check (failed.needsRefresh 3000 1000) "retry at inclusive 1000ms deadline"
  check (failed.needsRefresh 3001 1000) "retry after deadline"
  check (!failed.needsRefresh 1999 1000) "clock before failure mono is before deadline"

  -- Doubling sequence and 8000ms cap
  let f1 := base.applyResult 0 (.error "e1") ts
  check (f1.failureCount == 1 && f1.lastFailureMonoMs == some 0) "first failure state"
  check (!f1.needsRefresh 999 100) "first failure before deadline"
  check (f1.needsRefresh 1000 100) "first failure inclusive deadline"
  let f2 := f1.applyResult 1000 (.error "e2") ts
  check (f2.failureCount == 2 && f2.lastFailureMonoMs == some 1000) "second failure state"
  check (!f2.needsRefresh 2999 100) "second failure before 2000ms deadline"
  check (f2.needsRefresh 3000 100) "second failure inclusive deadline"
  let f3 := f2.applyResult 3000 (.error "e3") ts
  check (f3.failureCount == 3 && f3.lastFailureMonoMs == some 3000) "third failure state"
  check (!f3.needsRefresh 6999 100) "third failure before 4000ms deadline"
  check (f3.needsRefresh 7000 100) "third failure inclusive deadline"
  let f4 := f3.applyResult 7000 (.error "e4") ts
  check (f4.failureCount == 4 && f4.lastFailureMonoMs == some 7000) "fourth failure state"
  check (!f4.needsRefresh 14999 100) "fourth failure before 8000ms deadline"
  check (f4.needsRefresh 15000 100) "fourth failure inclusive deadline"
  let f5 := f4.applyResult 15000 (.error "e5") ts
  check (f5.failureCount == 5 && f5.lastFailureMonoMs == some 15000) "fifth failure state"
  check (!f5.needsRefresh 22999 100) "fifth failure still capped at 8000ms"
  check (f5.needsRefresh 23000 100) "fifth failure capped inclusive deadline"

  -- Success resets consecutive failure count and deadline
  let revived := f4.applyResult 16000 (.ok 42) ts
  check (revived.lastError == none) "success clears error"
  check (revived.failureCount == 0) "success resets failure count"
  check (revived.lastFailureMonoMs == none) "success resets failure mono"
  check (!revived.needsRefresh 16999 1000) "success fresh inside TTL"
  check (revived.needsRefresh 17000 1000) "success TTL boundary"
  let afterReset := revived.applyResult 17000 (.error "new") ts
  check (afterReset.failureCount == 1) "failure after success restarts count"
  check (!afterReset.needsRefresh 17999 1000) "backoff restarts at 1000ms"
  check (afterReset.needsRefresh 18000 1000) "restarted inclusive deadline"

  -- Empty cache still records backoff on cold failure
  let cold := base.applyResult 5000 (.error "cold") ts
  check (cold.lastGood == none) "cold failure no data"
  check (cold.failureCount == 1 && cold.lastFailureMonoMs == some 5000) "cold failure tracks backoff"
  check (!cold.needsRefresh 5999 100000) "cold failure backoff blocks before deadline"
  check (cold.needsRefresh 6000 100000) "cold failure backoff inclusive deadline"

  let st := failed.toState
  check (st.status == .stale) "failed refresh with good is stale"
  check (st.data == some 10) "stale preserves data"
  check (st.lastSuccessAt == some "10") "stale preserves timestamp"
  check (st.error == some "down") "stale exposes error"
  check (st.status != .unavailable) "stale is not unavailable"

  let failedEmpty := base.applyResult 2000 (.error "down") ts
  check (failedEmpty.lastGood == none) "empty error preserves none"
  check (failedEmpty.toState.status == .unavailable) "empty error unavailable"
  check (failedEmpty.toState.data == none) "unavailable no data"
  check (failedEmpty.toState.error == some "down") "unavailable reason kept"

  -- resolveFeed IO behavior
  let fetchCount ← IO.mkRef (0 : Nat)
  let outcome ← IO.mkRef (Except.ok 10 : Except String Nat)
  let nowRef ← IO.mkRef (1000 : Nat)
  let fetch : IO (Except String Nat) := do
    fetchCount.modify (· + 1)
    outcome.get
  let now : IO Nat := nowRef.get

  let (c1, s1) ← resolveFeed ({} : FeedCache Nat) 1000 false now fetch ts
  check (s1.status == .fresh) "initial success fresh"
  check (s1.data == some 10) "initial success data"
  check (s1.lastSuccessAt == some "10") "initial success timestamp"
  check (c1.lastSuccessMonoMs == some 1000) "initial mono stored"
  let n1 ← fetchCount.get
  check (n1 == 1) "initial fetch called once"

  nowRef.set 1999
  let (c2, s2) ← resolveFeed c1 1000 false now fetch ts
  let n2 ← fetchCount.get
  check (n2 == 1) "fresh cache bypasses fetch"
  check (s2.status == .fresh && c2.lastGood == c1.lastGood && c2.lastSuccessAt == c1.lastSuccessAt && c2.lastSuccessMonoMs == c1.lastSuccessMonoMs && c2.lastError == c1.lastError) "fresh cache returned unchanged"

  nowRef.set 2000
  outcome.set (.error "upstream down")
  let (c3, s3) ← resolveFeed c2 1000 false now fetch ts
  let n3 ← fetchCount.get
  check (n3 == 2) "expired cache fetches"
  check (s3.status == .stale) "expired failed refresh stale"
  check (s3.data == some 10) "expired failure preserves data"
  check (s3.lastSuccessAt == some "10") "expired failure preserves timestamp"
  check (c3.lastSuccessMonoMs == some 1000) "expired failure preserves mono"
  check (c3.lastError == some "upstream down") "expired failure records error"
  check (c3.failureCount == 1 && c3.lastFailureMonoMs == some 2000) "resolve failure records backoff"

  nowRef.set 2500
  let (c3b, _) ← resolveFeed c3 1000 false now fetch ts
  let n3b ← fetchCount.get
  check (n3b == 2) "backoff blocks retry inside 1000ms after failure"
  check (c3b.failureCount == 1 && c3b.lastFailureMonoMs == some 2000) "blocked retry keeps failure state"

  nowRef.set 2999
  let _ ← resolveFeed c3 1000 false now fetch ts
  let n3c ← fetchCount.get
  check (n3c == 2) "backoff blocks just before inclusive deadline"

  nowRef.set 3000
  outcome.set (.ok 11)
  let (c4, s4) ← resolveFeed c3 1000 false now fetch ts
  let n4 ← fetchCount.get
  check (n4 == 3) "backoff retries at inclusive deadline"
  check (s4.status == .fresh && s4.data == some 11) "retry success updates fresh"
  check (s4.lastSuccessAt == some "11") "retry success updates timestamp"
  check (c4.lastSuccessMonoMs == some 3000) "retry success updates mono"
  check (c4.lastError == none && c4.failureCount == 0 && c4.lastFailureMonoMs == none) "retry success resets backoff"

  -- Clock rollback on a clean cache still triggers refresh
  nowRef.set 2999
  outcome.set (.ok 11)
  let (c4r, _) ← resolveFeed c4 1000 false now fetch ts
  let n4r ← fetchCount.get
  check (n4r == 4) "clock rollback retries clean cache"
  check (c4r.lastSuccessMonoMs == some 2999) "clock rollback refresh updates mono"

  -- Force bypasses backoff and TTL; forced failure advances backoff
  nowRef.set 3100
  outcome.set (.error "forced fail")
  let (c5, s5) ← resolveFeed c4r 10000 true now fetch ts
  let n5 ← fetchCount.get
  check (n5 == 5) "forceRefresh bypasses TTL during fresh window"
  check (s5.status == .stale && s5.data == some 11) "forced failure stale"
  check (c5.failureCount == 1 && c5.lastFailureMonoMs == some 3100) "forced failure records backoff"

  nowRef.set 3200
  outcome.set (.ok 12)
  let _ ← resolveFeed c5 10000 false now fetch ts
  let n6 ← fetchCount.get
  check (n6 == 5) "backoff still blocks non-forced retry"

  nowRef.set 3300
  let (c6, s6) ← resolveFeed c5 10000 true now fetch ts
  let n7 ← fetchCount.get
  check (n7 == 6) "forceRefresh bypasses backoff"
  check (s6.status == .fresh && s6.data == some 12) "forced success during backoff fresh"
  check (c6.failureCount == 0 && c6.lastFailureMonoMs == none && c6.lastError == none) "forced success resets backoff"

  -- TTL expiry failure then backoff blocks even with force false, then succeeds
  nowRef.set 4300
  outcome.set (.error "ttl down")
  let (c7, s7) ← resolveFeed c6 1000 false now fetch ts
  let n8 ← fetchCount.get
  check (n8 == 7) "TTL expiry fetches"
  check (s7.status == .stale && s7.data == some 12) "TTL failure stale"
  check (c7.failureCount == 1 && c7.lastFailureMonoMs == some 4300) "TTL failure starts backoff"

  nowRef.set 5299
  let _ ← resolveFeed c7 1000 false now fetch ts
  let n9 ← fetchCount.get
  check (n9 == 7) "TTL failure backoff blocks despite allowed window"
  nowRef.set 5300
  outcome.set (.error "ttl down 2")
  let (c8, _) ← resolveFeed c7 1000 false now fetch ts
  let n10 ← fetchCount.get
  check (n10 == 8) "second failure at inclusive deadline"
  check (c8.failureCount == 2 && c8.lastFailureMonoMs == some 5300) "second failure doubles delay"
  nowRef.set 7299
  let _ ← resolveFeed c8 1000 false now fetch ts
  let n11 ← fetchCount.get
  check (n11 == 8) "second failure blocks before 2000ms deadline"
  nowRef.set 7300
  outcome.set (.ok 13)
  let (c9, s9) ← resolveFeed c8 1000 false now fetch ts
  let n12 ← fetchCount.get
  check (n12 == 9) "second failure retries at inclusive deadline"
  check (s9.status == .fresh && s9.data == some 13) "recovery after doubling fresh"
  check (c9.failureCount == 0) "recovery resets count"

  -- Cold empty cache: backoff applies through resolveFeed, including deadline
  let rc ← IO.mkRef (0 : Nat)
  let outc ← IO.mkRef (Except.error "cold" : Except String Nat)
  let nowc ← IO.mkRef (10000 : Nat)
  let fc : IO (Except String Nat) := do
    rc.modify (· + 1)
    outc.get
  let nc : IO Nat := nowc.get
  let (d1, e1) ← resolveFeed ({} : FeedCache Nat) 10000 false nc fc ts
  let r1 ← rc.get
  check (r1 == 1) "R3 cold failure fetches once"
  check (e1.status == .unavailable) "R3 cold failure unavailable"
  check (d1.failureCount == 1 && d1.lastFailureMonoMs == some 10000) "R3 cold failure backoff state"
  nowc.set 10999
  let _ ← resolveFeed d1 10000 false nc fc ts
  let r2 ← rc.get
  check (r2 == 1) "R3 cold failure blocks before deadline"
  nowc.set 11000
  outc.set (.ok 99)
  let (d2, e2) ← resolveFeed d1 10000 false nc fc ts
  let r3 ← rc.get
  check (r3 == 2) "R3 cold failure retries at inclusive deadline"
  check (e2.status == .fresh && e2.data == some 99) "R3 cold retry fresh"
  check (d2.failureCount == 0 && d2.lastFailureMonoMs == none) "R3 cold retry resets backoff"

  -- TTL expiry failure then force bypass during backoff
  nowc.set 21000
  outc.set (.error "cold again")
  let (d3, e3) ← resolveFeed d2 10000 false nc fc ts
  let r4 ← rc.get
  check (r4 == 3) "R3 second upstream failure after TTL"
  check (e3.status == .stale && e3.data == some 99) "R3 stale after failure with data"
  check (d3.failureCount == 1 && d3.lastFailureMonoMs == some 21000) "R3 failure mono from failed attempt"
  nowc.set 21100
  outc.set (.ok 100)
  let (d4, e4) ← resolveFeed d3 10000 true nc fc ts
  let r5 ← rc.get
  check (r5 == 4) "R3 force bypasses backoff"
  check (e4.status == .fresh && e4.data == some 100) "R3 forced retry fresh"
  check (d4.failureCount == 0 && d4.lastError == none) "R3 forced success resets backoff"
  nowc.set 21200
  let _ ← resolveFeed d4 10000 false nc fc ts
  let r6 ← rc.get
  check (r6 == 4) "R3 fresh cache reuses without fetch after reset"

  -- Release 4: suppress stale data at age >= 60000ms, retaining cache,
  -- including while backoff blocks fetching.
  check (staleMaxAgeMs == 60000) "stale max age is 60000ms"
  let rs ← IO.mkRef (0 : Nat)
  let outs ← IO.mkRef (Except.ok 7 : Except String Nat)
  let nows ← IO.mkRef (0 : Nat)
  let fs : IO (Except String Nat) := do
    rs.modify (· + 1)
    outs.get
  let ns : IO Nat := nows.get
  let (r1, q1) ← resolveFeed ({} : FeedCache Nat) 100000 false ns fs ts
  check (q1.status == .fresh && q1.data == some 7) "R4 initial fresh"
  -- Fresh long-TTL cache is not suppressed by the stale-age rule.
  nows.set 70000
  let (_r1f, q1f) ← resolveFeed r1 100000 false ns fs ts
  let nf ← rs.get
  check (nf == 1) "R4 fresh aged cache still reused"
  check (q1f.status == .fresh && q1f.data == some 7) "R4 fresh aged not suppressed"
  -- Failed refresh at exactly age 60000 returns unavailable but retains cache.
  outs.set (.error "aged failure")
  let (r2, q2) ← resolveFeed r1 100000 true ns fs ts
  let n2 ← rs.get
  check (n2 == 2) "R4 forced refresh fetches"
  check (q2.status == .unavailable && q2.data == none) "R4 stale at age 60000 suppressed"
  check (q2.error == some "aged failure" && q2.lastSuccessAt == some "7") "R4 suppressed keeps error/timestamp"
  check (r2.lastGood == some 7 && r2.lastSuccessMonoMs == some 0) "R4 suppression retains cache data"
  check (r2.failureCount == 1 && r2.lastFailureMonoMs == some 70000) "R4 failure state retained"
  -- Within backoff after failure: no fetch, still unavailable, cache unchanged.
  nows.set 70100
  let (r3, q3) ← resolveFeed r2 100000 false ns fs ts
  let n3 ← rs.get
  check (n3 == 2) "R4 backoff still blocks fetch"
  check (q3.status == .unavailable && q3.data == none) "R4 suppressed during backoff"
  check (r3.lastGood == some 7 && r3.failureCount == 1 && r3.lastFailureMonoMs == some 70000) "R4 backoff retains cache unchanged"
  -- After 60000ms since last success, recent stale data still serves.
  nows.set 90000
  outs.set (.error "recent failure")
  let (_r4, q4) ← resolveFeed r1 100000 true ns fs ts
  check (q4.status == .unavailable && q4.data == none) "R4 another aged failure suppressed"
  -- Pure projection boundary checks: 59999 serves stale, 60000 suppresses.
  let agedBase : FeedCache Nat := { lastGood := some 5, lastSuccessAt := some "t5", lastSuccessMonoMs := some 1000, lastError := some "e", failureCount := 1, lastFailureMonoMs := some 2000 }
  let st59999 := agedBase.toStateAt 60999
  check (st59999.status == .stale && st59999.data == some 5) "R4 age 59999 stale served"
  let st60000 := agedBase.toStateAt 61000
  check (st60000.status == .unavailable && st60000.data == none) "R4 age 60000 suppressed"
  check (st60000.error == some "e" && st60000.lastSuccessAt == some "t5") "R4 suppressed metadata"
  check (agedBase.lastGood == some 5 && agedBase.lastError == some "e") "R4 pure suppression retains source cache"

  -- Release 5: shared concurrent entry point and commit ordering.
  let rc : FeedCache Nat := {}
  let newer := rc.applyResult 200 (.ok 20) ts
  let rejectedOk := newer.commitIfNewer 100 (.ok 1) ts
  check (rejectedOk.lastGood == some 20 && rejectedOk.lastSuccessMonoMs == some 200 &&
    rejectedOk.lastCommitMonoMs == some 200) "R5 older ok rejected"
  let rejectedErr := newer.commitIfNewer 150 (.error "late") ts
  check (rejectedErr.lastError == none && rejectedErr.failureCount == 0 &&
    rejectedErr.lastCommitMonoMs == some 200 && rejectedErr.lastGood == some 20) "R5 older error rejected"
  let equalCommit := newer.commitIfNewer 200 (.ok 21) ts
  check (equalCommit.lastGood == some 21 && equalCommit.lastCommitMonoMs == some 200) "R5 equal timestamp accepted"
  let newerCommit := newer.commitIfNewer 300 (.ok 30) ts
  check (newerCommit.lastGood == some 30 && newerCommit.lastCommitMonoMs == some 300) "R5 newer accepted"
  let lateErrorOnGood := newer.commitIfNewer 300 (.error "later") ts
  check (lateErrorOnGood.lastError == some "later" && lateErrorOnGood.lastGood == some 20 &&
    lateErrorOnGood.lastCommitMonoMs == some 300 && lateErrorOnGood.failureCount == 1) "R5 accepted error commits"

  let shared ← IO.mkRef ({} : FeedCache Nat)
  let sharedNow ← IO.mkRef (0 : Nat)
  let sharedOut ← IO.mkRef (Except.ok 100 : Except String Nat)
  let sharedFetches ← IO.mkRef (0 : Nat)
  let sharedFetch : IO (Except String Nat) := do
    sharedFetches.modify (· + 1)
    sharedOut.get
  let sharedNs : IO Nat := sharedNow.get
  let sq1 ← resolveShared shared 100000 false sharedNs sharedFetch ts
  check (sq1.status == .fresh && sq1.data == some 100) "R5 initial shared fresh"
  let sc1 ← shared.get
  check (sc1.lastGood == some 100 && sc1.lastCommitMonoMs == some 0) "R5 initial shared commit"
  sharedNow.set 10
  let sq2 ← resolveShared shared 100000 false sharedNs sharedFetch ts
  let sf2 ← sharedFetches.get
  check (sf2 == 1 && sq2.status == .fresh && sq2.data == some 100) "R5 shared fresh reuse"
  sharedNow.set 20
  sharedOut.set (.error "down")
  let sq3 ← resolveShared shared 100000 true sharedNs sharedFetch ts
  check (sq3.status == .stale && sq3.data == some 100 && sq3.error == some "down") "R5 shared failure stale"
  let sf3 ← sharedFetches.get
  check (sf3 == 2) "R5 shared force fetch"
  sharedNow.set 30
  let sq4 ← resolveShared shared 100000 false sharedNs sharedFetch ts
  let sf4 ← sharedFetches.get
  check (sf4 == 2 && sq4.status == .stale) "R5 shared backoff blocks"

  let sref ← IO.mkRef ({} : FeedCache Nat)
  let count ← IO.mkRef (0 : Nat)
  let nowA : IO Nat := pure 100
  let nowB : IO Nat := pure 200
  let fetchA : IO (Except String Nat) := do
    count.modify (· + 1)
    IO.sleep 120
    pure (.ok 1)
  let fetchB : IO (Except String Nat) := do
    count.modify (· + 1)
    IO.sleep 20
    pure (.ok 2)
  let tA ← IO.asTask (resolveShared sref 100000 true nowA fetchA ts)
  let tB ← IO.asTask (resolveShared sref 100000 true nowB fetchB ts)
  let rB ← IO.wait tB
  let sB ← match rB with | .ok v => pure v | .error e => throw e
  let rA ← IO.wait tA
  let sA ← match rA with | .ok v => pure v | .error e => throw e
  let final ← sref.get
  let cf ← count.get
  check (cf == 2) "R5 overlapping fetches both executed"
  check (sB.data == some 2 && final.lastGood == some 2 &&
    final.lastSuccessMonoMs == some 200 && final.lastCommitMonoMs == some 200)
    "R5 newer completion committed"
  check (sA.data == some 2 && final.lastGood == some 2) "R5 older completion never overwrites newer"

  let eref ← IO.mkRef ({} : FeedCache Nat)
  let ecount ← IO.mkRef (0 : Nat)
  let fetchEOld : IO (Except String Nat) := do
    ecount.modify (· + 1)
    IO.sleep 100
    pure (.error "late old error")
  let fetchENew : IO (Except String Nat) := do
    ecount.modify (· + 1)
    IO.sleep 15
    pure (.ok 9)
  let tEO ← IO.asTask (resolveShared eref 100000 true nowA fetchEOld ts)
  let tEN ← IO.asTask (resolveShared eref 100000 true nowB fetchENew ts)
  let rEN ← IO.wait tEN
  let _sEN ← match rEN with | .ok v => pure v | .error e => throw e
  let rEO ← IO.wait tEO
  let sEO ← match rEO with | .ok v => pure v | .error e => throw e
  let efinal ← eref.get
  check (efinal.lastGood == some 9) "R5 older concurrent error preserves good"
  check (efinal.lastError.isNone) "R5 older concurrent error preserves no error"
  check (efinal.lastCommitMonoMs == some 200) "R5 older concurrent error preserves commit"
  check (sEO.data == some 9) "R5 older concurrent error returns winner"

  IO.println "All weather cache tests passed"
