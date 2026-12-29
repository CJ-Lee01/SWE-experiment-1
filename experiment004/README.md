# Experiment 004 · Rattle and SQLite

Run in Ubuntu x86-64 with libsqlite3.so.0. From PowerShell in experiment004:

    wsl -d Ubuntu -- ./todos add "Buy milk"
    wsl -d Ubuntu -- ./todos list
    wsl -d Ubuntu -- bash test-native.sh

Each invocation opens todos.db in the current working directory. The list
prints one title per row in insertion order. There are no updates or deletes.
The tests work in a temporary directory. The older Python/Rust prototype
is separate and unnecessary for the native application.

## Rebuild

    wsl -d Ubuntu -- bash build-native.sh

The script expects a bootstrapped anthropics/rattle checkout at
~/rattle-todo-004 (override RATTLE_ROOT), commit
3237c1496bb7566637d2bacf51c67d8c984d4e56, with Bazel 9.3.1 in its bin
directory or PATH. It copies the project into rattle/todo in that checkout,
overwriting the corresponding build and source files there. Edit this
experiment's sources. See planner.log and cli.log for separate build results.
The compiler bootstrap has already completed. Do not rerun it to build the app.

## Security claim

The planner in src/lib.rt is total. For every byte slice, the first result
is 1 and the second has exactly the input bytes. Rattle checks both postconditions
when building //todo:todo using proofs/Lib.antt. The standalone AnTT model in
proof/ is separate. Run bash check.sh for that model.

The CLI in cli/src/main.rt directly imports the SQLite C API. Only fixed
schema, insert and list statements reach sqlite3_prepare_v2. An add requires
ID 1, binds the title to parameter 1 with sqlite3_bind_text, then steps and
finalizes the statement. The title bytes are static argv data. No quoting
or interpolation is performed. The executable needs no Python adapter.

The foreign caller target uses proved = False. The mapping from 1 to the
insert, argument handling, FFI safety and SQLite behavior remain trusted.
The planner proof does not establish end-to-end absence of SQL injection.
The native tests check observed behavior. The compiler's matching bootstrap
stages establish reproducibility, not a proof of compiler correctness.

## Extended SQL injection verification

See [verified/README.md](verified/README.md) for the separate checked CLI, C adapter checks and negative controls. The commands above remain for the original prototype.
