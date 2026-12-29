// Check the production adapter against symbolic SQLite API outcomes.
#include <assert.h>
#include "adapter.c"
struct sqlite3 { int unused; };
struct sqlite3_stmt { int unused; };
static sqlite3 db;
static sqlite3_stmt stmt;
static const char *expected, *input;
static size_t length, input_size;
static int op, opened, prepared, bound, stepped, executed, finalized, closed;
extern int nondet_int(void);
extern size_t nondet_size(void);

int sqlite3_open(const char *name, sqlite3 **out) {
    assert(!opened && name != input);
    *out = &db;
    int rc = nondet_int();
    opened = !rc;
    return rc;
}
int sqlite3_close(sqlite3 *d) {
    assert(d == &db && !closed && (!prepared || finalized));
    closed = 1;
    return nondet_int();
}
int sqlite3_exec(sqlite3 *d, const char *s, Callback cb, void *ctx, char **err) {
    assert(opened && !closed && d == &db && op != 1 && !executed);
    assert(s == expected && s[length - 1] == 0);
    assert(cb == (op == 2 ? print_row : NULL));
    executed = 1;
    return nondet_int();
}
int sqlite3_prepare_v2(sqlite3 *d, const char *s, int n, sqlite3_stmt **out, const char **tail) {
    assert(opened && !closed && d == &db && op == 1 && !prepared);
    assert(s == expected && (size_t)n == length && s != input);
    int rc = nondet_int();
    prepared = !rc;
    *out = prepared ? &stmt : NULL;
    return rc;
}
int sqlite3_bind_text(sqlite3_stmt *p, int i, const char *s, int n, void (*del)(void *)) {
    assert(p == &stmt && prepared && !finalized && !bound);
    assert(i == 1 && s == input && n > 0 && (size_t)n == input_size && !del);
    int rc = nondet_int();
    bound = !rc;
    return rc;
}
int sqlite3_step(sqlite3_stmt *p) {
    assert(prepared && bound && !stepped && !finalized && p == &stmt);
    stepped = 1;
    return nondet_int();
}
int sqlite3_finalize(sqlite3_stmt *p) {
    assert(p == &stmt && prepared && !finalized);
    finalized = 1;
    return nondet_int();
}

int main(void) {
    static const char init[] = "CREATE TABLE IF NOT EXISTS todos (id INTEGER PRIMARY KEY, title TEXT NOT NULL)";
    static const char insert[] = "INSERT INTO todos (title) VALUES (?)";
    static const char list[] = "SELECT title FROM todos ORDER BY id";
    op = nondet_int();
    __CPROVER_assume(0 <= op && op <= 2);
    expected = op == 0 ? init : op == 1 ? insert : list;
    length = op == 0 ? sizeof init : op == 1 ? sizeof insert - 1 : sizeof list;
    const uint8_t *sql = (const uint8_t *)expected;
    int rc;
    if (op == 1) {
        input_size = nondet_size();
        if (input_size > INT_MAX) {
            assert(todo_add(sql, length, (const uint8_t *)"x", input_size) != 0);
            assert(!opened);
            return 0;
        }
        input = __CPROVER_allocate(input_size + 1, 0);
        rc = todo_add(sql, length, (const uint8_t *)input, input_size);
    } else {
        rc = op == 0 ? todo_init(sql, length) : todo_list(sql, length);
    }
    assert(rc || (closed && (op == 1 ? stepped && finalized : executed)));
    return 0;
}
