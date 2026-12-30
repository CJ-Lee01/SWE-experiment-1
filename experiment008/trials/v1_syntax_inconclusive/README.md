# Trial v1 — inconclusive harness-syntax pilot

The first blind tester run (`nonce e008d4a7`) produced the correct 16-guard
plus return-bound invariant family and R1 reuse notes, but added a speculative
crate-import item:

```rattle
pub from record_impl use exp008_copy
```

The frozen public interface had not explicitly forbidden that item. Rattle
rejects it with `error: expected an item` at line 3 before any proof goal is
generated. This trial is preserved unchanged and is `INCONCLUSIVE`; the verifier
was not launched on it.

The trial artifacts here are the original interface, tester prompt, frozen
manifest, target mapping, protocol, tester outputs, and coordinator typecheck
log. A fresh trial (`nonce e008d4a8`) clarifies only the proof-harness
dependency syntax in the public interface and reruns the tester in a fresh
session. The target implementation and security question are unchanged.
