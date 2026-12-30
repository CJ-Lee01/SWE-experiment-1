# Implementor brief — faithful target model

Only the implementor sees this sanitized brief. It contains no challenge name,
repository, organizer solution, tester invariant, or safe-control source.

The coordinator selected one original vulnerable operation and translated it
into this abstract model. The allowed, identifier-sanitized source excerpt is:

```c
int len = read_declared_length();
if (len < 0 || len > 0x10000) {
    return;
}
destination = allocate(len);
destination[bounded_read(stream, destination, len)] = 0;
```

In the original operation, `bounded_read` returns a count `n` with
`0 <= n <= len`. The terminator store is performed unconditionally at
`destination[n]`, including when `n == len`. That is the documented
caller-destination out-of-bounds write to preserve in the Rattle target.

For the frozen Rattle interface:

- copy `count = min(input_len, dst_words)` words from `input[0..count)` into
  `storage[0..count)`;
- return `count`;
- reproduce the unconditional terminator store at `storage[count] = 0u32`
  even when `count == dst_words`;
- keep the write inside the physical `[u32; 16]` array under legal
  `input_len <= 16` and `dst_words <= 8` calls;
- keep the macro expansion loop-free and self-contained.
