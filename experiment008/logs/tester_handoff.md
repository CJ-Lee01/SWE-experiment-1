# Tester handoff

- Role: tester, fresh Pi session, exact model `deepseek/deepseek-flash`, tools
  `read,write,edit` only.
- Active trial: v2, nonce `e008d4a8`, workspace `.staging/tester-e008d4a8`.
- Files created and frozen: `check.rt`
  (`deb58536df64537de3ee36972e9031c1cacf649f1166d3f3d66a15ee7ec6f534`) and
  `reuse_notes.md`
  (`f70309569bcffc3bd236a54593e25a8a305d004132db9fb6d22f9576a33a3957`).
- Invariant: 17 `#[total]` functions, one explicit `assert!` each —
  `EXP008_GUARD_0`..`EXP008_GUARD_15` and `EXP008_RETURN_LE_DST`.
- Predicates: `i < dst_words || storage[i] == before[i]` for every physical
  index `0..15`, and `ret <= dst_words`; only precondition
  `input_len ≤ 16 × dst_words ≤ 8`.
- Reuse classification: overall **R1 (schema reuse)**; coordinator tactic
  `proofs_Lib.antt` reused literally (R0). No R2/R3 parts.
- Blockers: none.
- Prior failed run: tester trial v1 (`nonce e008d4a7`) emitted an invalid
  `pub from record_impl use exp008_copy` item; Rattle rejected it with
  `error: expected an item` during typecheck before proof evaluation. Trial v1
  is preserved unchanged under `trials/v1_syntax_inconclusive/` and marked
  `INCONCLUSIVE`. Trial v2 clarified only the harness dependency syntax.
