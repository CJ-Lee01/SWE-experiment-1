import Weather.Cache

open Weather

private def assertBool (name : String) (cond : Bool) : IO Unit := do
  if cond then
    pure ()
  else
    throw (IO.userError s!"FAIL: {name}")

private def mkCache (v : Nat) (ts : String) (ms : Nat) : FeedCache Nat :=
  { lastGood := some v, lastSuccessAt := some ts, lastSuccessMonoMs := some ms, lastError := none }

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
  assertBool "cold failure retries within TTL" (FeedCache.needsRefresh entry 150 1000)
  -- Immediate retry after a cold failure, even though no success time exists yet.
  let (entry2, st2, calls2) ← fetches entry 1000 false 150 (.error "still down")
  assertBool "cold retry fetched" (calls2 == 1)
  assertBool "cold retry stays unavailable" (entry2.lastGood == none && entry2.lastError == some "still down" && st2.status == .unavailable && st2.data == none && st2.lastSuccessAt == none)
  let (entry3, st3, calls3) ← fetches entry2 1000 false 160 (.ok 5)
  assertBool "cold retry success fetched" (calls3 == 1)
  assertBool "cold retry success fresh" (preserved entry3 5 "5" 160 && entry3.lastError == none && st3.status == .fresh && st3.data == some 5 && st3.lastSuccessAt == some "5")
  assertBool "success after cold retry is fresh within TTL" (!FeedCache.needsRefresh entry3 200 1000)

private def testForceAndRetry : IO Unit := do
  let cache := mkCache 7 "t7" 1000
  -- Forced failure within TTL preserves data/times and becomes stale.
  let (entry, st, calls) ← fetches cache 10000 true 2000 (.error "forced fail")
  assertBool "forced fetch happens" (calls == 1)
  assertBool "forced failure preserves" (preserved entry 7 "t7" 1000 && entry.lastError == some "forced fail" && st.status == .stale && st.data == some 7 && st.lastSuccessAt == some "t7")
  assertBool "stale entry retries next time" (FeedCache.needsRefresh entry 2001 10000)
  -- Next ordinary request retries even though last success is within TTL; failure still stale.
  let (entry2, st2, calls2) ← fetches entry 10000 false 2100 (.error "still down")
  assertBool "retry after failure occurs" (calls2 == 1)
  assertBool "retry failure preserves" (preserved entry2 7 "t7" 1000 && entry2.lastError == some "still down" && st2.status == .stale && st2.data == some 7 && st2.lastSuccessAt == some "t7")
  -- Successful retry clears error and updates everything.
  let (entry3, st3, calls3) ← fetches entry2 10000 false 2200 (.ok 8)
  assertBool "successful retry fetched" (calls3 == 1)
  assertBool "successful retry clears error" (preserved entry3 8 "8" 2200 && entry3.lastError == none && st3.status == .fresh && st3.data == some 8 && st3.lastSuccessAt == some "8" && st3.error == none)
  -- Forced success bypasses TTL.
  let (entry4, st4, calls4) ← fetches cache 10000 true 1500 (.ok 12)
  assertBool "forced success updates" (calls4 == 1 && preserved entry4 12 "12" 1500 && st4.status == .fresh && st4.data == some 12)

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

def main : IO Unit := do
  testFreshAndTtl
  testSuccessfulRefresh
  testFailedRefreshPreserves
  testUnavailable
  testForceAndRetry
  testCompatibilitySurface
  IO.println "All Weather.Cache release-2 tests passed (6 groups)."
