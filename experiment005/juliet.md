# Juliet C negative-index 01 curation

**Reviewed:** 2026-12-28 · independent read-only text inspection. No code was compiled, executed, or verified (no CBMC).

## Source selection and label note

`arichardson/juliet-test-suite-c` at commit `f88433e3443648a17671398797a04ea1f8e1a274` is Juliet Test Suite for C/C++ 1.3 with 118 CWE directories. It has **no** `CWE129_Improper_Validation_of_Array_Index` directory. The C files tagged `CWE129` are sources inside CWE121/CWE122/CWE126 and their bad sinks check `data >= 0` while omitting the upper bound, so they are not negative-index cases.

The Juliet C negative-index `fgets`/`fscanf` 01 pair is implemented under CWE124/CWE127 with source CWE839. Selected primary file:

- Path: `testcases/CWE124_Buffer_Underwrite/s01/CWE124_Buffer_Underwrite__CWE839_fgets_01.c`
- Raw pinned URL: <https://raw.githubusercontent.com/arichardson/juliet-test-suite-c/f88433e3443648a17671398797a04ea1f8e1a274/testcases/CWE124_Buffer_Underwrite/s01/CWE124_Buffer_Underwrite__CWE839_fgets_01.c>
- SHA-256: `9b679b7e1cf230ea23d99e7706516eace54ec03269e306ab0fbd4c0c5cf8c0a1`
- Sibling `fscanf` 01: `testcases/CWE124_Buffer_Underwrite/s01/CWE124_Buffer_Underwrite__CWE839_fscanf_01.c`, SHA-256 `fafa57431266c1291dfe2378c30cabc41d4dba3d876d88bf0047d98191e992b5`, raw pinned URL <https://raw.githubusercontent.com/arichardson/juliet-test-suite-c/f88433e3443648a17671398797a04ea1f8e1a274/testcases/CWE124_Buffer_Underwrite/s01/CWE124_Buffer_Underwrite__CWE839_fscanf_01.c>.

The file header self-describes: `CWE: 124 Buffer Underwrite`, `BadSource: fgets Read data from the console using fgets()`, `GoodSink: Ensure the array index is valid`, `BadSink: Improperly check the array index by not checking the lower bound`, `Flow Variant: 01 Baseline`.

## Terms evidence

- License file raw pinned URL: <https://raw.githubusercontent.com/arichardson/juliet-test-suite-c/f88433e3443648a17671398797a04ea1f8e1a274/LICENSE>
- SHA-256: `e2cedbc8f50278fce600d9e4996b153c91f3d49124acf98c43c3c02c418f4afa`
- Text states the software is not subject to copyright protection and is in the public domain, cites 17 USC 105 for Juliet C/C++ 1.3, and offers it under the CC0 1.0 Public Domain License to the extent NIST may claim foreign rights.
- Root `README.md` identifies the source as Juliet C/C++ 1.3 from NIST SARD and describes good/bad binaries. Raw pinned URL: <https://raw.githubusercontent.com/arichardson/juliet-test-suite-c/f88433e3443648a17671398797a04ea1f8e1a274/README.md>, SHA-256 `1082b21b5affc92c1fa9c44dd930471031bf574f610f9857ed3575f0fe7fa819`.

## Sink comparison

Both sinks operate on the same local `int buffer[10] = { 0 };` and write `buffer[data] = 1;` after an index predicate:

| Function | Source of `data` | Check before `buffer[data] = 1` | Negative index `-1` | Normal index `7` |
|---|---|---|---|---|
| `CWE124_Buffer_Underwrite__CWE839_fgets_01_bad()` | `fgets` + `atoi` | `if (data < 10)` only | **Accepted**: writes `buffer[-1]` | Accepted: writes `buffer[7]` and prints 10 entries |
| `goodB2G()` (BadSource + GoodSink) | `fgets` + `atoi` | `if (data >= 0 && data < (10))` | Rejected; prints `ERROR: Array index is out-of-bounds` | Accepted: writes `buffer[7]` and prints 10 entries |
| `goodG2B()` (GoodSource + BadSink) | fixed `data = 7` | `if (data < 10)` only | Not reachable | Accepted: writes `buffer[7]` and prints 10 entries |

The good `fscanf` sibling has the identical predicate split, with `fscanf(stdin, "%d", &data)` replacing `fgets` + `atoi`.

## Same external input and normal case

- **Shared source:** `bad()` and `goodB2G()` both read an external integer from stdin via `fgets(inputBuffer, CHAR_ARRAY_SIZE, stdin)` and `atoi(inputBuffer)` (or `fscanf(stdin, "%d", &data)` in the sibling). Each function performs its own read, so supplying the same value twice exercises both; the predicates and sink are otherwise matched.
- **Normal case:** external integer `7`. In the bad sink, `7 < 10` is true; in the good sink, `7 >= 0 && 7 < 10` is true. Both write `buffer[7] = 1` and print the same 10-element buffer. `goodG2B()` also uses `7`, so the published good entry point preserves the normal case.
- **Violation case:** external integer `-1`. The bad sink accepts it because `-1 < 10`; the good sink rejects it because the lower-bound check fails. This is a behavioral sink difference, not only an assertion difference.

## Status

Text-only curation. No supplied source was built, run, or handed to a verifier; no hashes of generated binaries or runtime behavior are claimed. The ordinary `fgets` failure path initializes `data = -1`, which also passes the bad sink's lower-bound-free check, but that path was not executed.
