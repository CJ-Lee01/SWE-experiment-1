# Spec

Private grade card authorization.

**Invariant:** a requester may read a private grade card if and only if the requester is the owner. Class membership must never grant access.

**C assertion:** `assert(allowed == (requester == owner));`

**Required normal case:** requester == owner (e.g. 7, 7); `allowed` must be true.

**Flawed case (now denied):** requester 2, owner 7, same class; `allowed` must be false.
