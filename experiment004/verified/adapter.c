#include <stddef.h>
#include <stdint.h>
#include <limits.h>
#include <stdio.h>

typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
typedef int (*Callback)(void *, int, char **, char **);
extern int sqlite3_open(const char *, sqlite3 **);
extern int sqlite3_close(sqlite3 *);
extern int sqlite3_exec(sqlite3 *, const char *, Callback, void *, char **);
extern int sqlite3_prepare_v2(sqlite3 *, const char *, int, sqlite3_stmt **, const char **);
extern int sqlite3_bind_text(sqlite3_stmt *, int, const char *, int, void (*)(void *));
extern int sqlite3_step(sqlite3_stmt *);
extern int sqlite3_finalize(sqlite3_stmt *);

static int print_row(void *ctx, int n, char **values, char **columns) {
    (void)ctx;
    (void)columns;
    return n != 1 || !values[0] || puts(values[0]) < 0;
}

static uint8_t fixed(const uint8_t *sql, size_t len, Callback callback) {
    if (!len || sql[len - 1] != 0) return 1;
    sqlite3 *db = NULL;
    int rc = sqlite3_open("todos.db", &db);
    if (!rc) rc = sqlite3_exec(db, (const char *)sql, callback, NULL, NULL);
    if (db && sqlite3_close(db)) return 1;
    return rc != 0;
}

uint8_t todo_init(const uint8_t *sql, size_t len) {
    return fixed(sql, len, NULL);
}

uint8_t todo_list(const uint8_t *sql, size_t len) {
    return fixed(sql, len, print_row);
}

uint8_t todo_add(const uint8_t *sql, size_t len, const uint8_t *title, size_t n) {
    if (!n || n > INT_MAX || !len || len > INT_MAX) return 1;
    sqlite3 *db = NULL;
    sqlite3_stmt *stmt = NULL;
    int rc = sqlite3_open("todos.db", &db);
    if (!rc) rc = sqlite3_prepare_v2(db, (const char *)sql, (int)len, &stmt, NULL);
    // NULL destructor = SQLITE_STATIC. The borrow lasts until finalize.
    if (!rc) rc = sqlite3_bind_text(stmt, 1, (const char *)title, (int)n, NULL);
    if (!rc) rc = sqlite3_step(stmt) == 101 ? 0 : 1;
    if (stmt && sqlite3_finalize(stmt)) rc = 1;
    if (db && sqlite3_close(db)) rc = 1;
    return rc != 0;
}
