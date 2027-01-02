# Pi role launch failures — Experiment 012

Two initial launches failed before starting because the sandbox denied Pi's
own lock-file creation. Both were retried in fresh sessions with the required
permission.

## Implementor launch failure

- **Task:** blind implementor role for Experiment 012.
- **Start/end:** 2027-01-02T14:16:07Z to 2027-01-02T14:16:10Z.
- **Runtime/cutoff:** exited after about 3 seconds; 1200-second timeout was not
  reached; `timed_out=false`, `exit_code=1`.
- **Observed error:** Node `fs.mkdirSync` failed with `EPERM: operation not
  permitted, mkdir 'C:\Users\chunj\.pi\agent\trust.json.lock'` during Pi's
  `acquireLock`/`lockSync` startup path.
- **Verified cause:** sandbox restriction blocked writes outside the workspace
  to Pi's lock path. No model/tool-call error occurred.
- **Partial artifact:** none; no `impl.c` or notes were created by the failed
  attempt. Only the pre-staged input files existed.
- **Retry:** fresh session with appropriate permission completed successfully
  (`exit_code=0`, no timeout). Full successful log is `implementor_raw.log`.

## Tester launch failure

- **Task:** blind tester role for Experiment 012.
- **Start/end:** 2027-01-02T14:16:08Z to 2027-01-02T14:16:10Z.
- **Runtime/cutoff:** exited after about 2 seconds; 1200-second timeout was not
  reached; `timed_out=false`, `exit_code=1`.
- **Observed error:** identical Node `EPERM` on
  `C:\Users\chunj\.pi\agent\trust.json.lock`.
- **Verified cause:** sandbox restriction on Pi's lock path.
- **Partial artifact:** none; no `check.c` or notes were created by the failed
  attempt. Only the pre-staged input files existed.
- **Retry:** fresh session with appropriate permission completed successfully
  (`exit_code=0`, no timeout). Full successful log is `tester_raw.log`.
