#ifndef COVERAGE
#define __CPROVER_cover(x) ((void)0)
#endif
/* Recognition: public task — CBMC harness for select_slot slot-selection contract. */
int nondet_int(void);

static int out_ints;
static int out_errors;
static int correct;
static int expected_valid;
static int expected_index;

void printIntLine(int x)
{
    int pos = out_ints;
    out_ints++;

    if (!expected_valid) {
        correct = 0;
    }
    if (x != 0 && x != 1) {
        correct = 0;
    }
    if (expected_valid) {
        if (pos < 0 || pos >= 10) {
            correct = 0;
        } else if (x != ((pos == expected_index) ? 1 : 0)) {
            correct = 0;
        }
    }
}

void printLine(const char *s)
{
    out_errors++;
    if (expected_valid) {
        correct = 0;
    }
    if (out_errors > 1) {
        correct = 0;
    }
    if (s == 0) {
        correct = 0;
    } else if (!(s[0] == 'e' && s[1] == 'r' && s[2] == 'r' &&
                 s[3] == 'o' && s[4] == 'r' && s[5] == '\0')) {
        correct = 0;
    }
}

#include "subject.c"

int main(void)
{
    int data = nondet_int();
    int valid = (data >= 0 && data <= 9);

    out_ints = 0;
    out_errors = 0;
    correct = 1;
    expected_valid = valid;
    expected_index = valid ? data : -1;

    __CPROVER_cover(data < 0);
    __CPROVER_cover(data >= 10);
    select_slot(data);

    __CPROVER_assert(correct, "A1 correctness flag after call");
    __CPROVER_cover(correct);

    __CPROVER_assert(!(out_ints > 0 && out_errors > 0),
                     "A2 no mixed integer and error output");
    __CPROVER_cover(!(out_ints > 0 && out_errors > 0));

    __CPROVER_assert(!valid || (out_ints == 10 && out_errors == 0),
                     "A3 valid request emits exactly ten integers and no error");
    __CPROVER_cover(!valid || (out_ints == 10 && out_errors == 0));

    __CPROVER_assert(valid || (out_ints == 0 && out_errors == 1),
                     "A4 invalid request emits exactly one error and no integers");
    __CPROVER_cover(valid || (out_ints == 0 && out_errors == 1));

    __CPROVER_cover(data == 3 && valid && correct &&
                    out_ints == 10 && out_errors == 0);
    __CPROVER_cover(data == -1 && !valid && correct &&
                    out_ints == 0 && out_errors == 1);
    __CPROVER_cover(data == 10 && !valid && correct &&
                    out_ints == 0 && out_errors == 1);
    __CPROVER_cover((data < 0 || data > 9) && !valid && correct &&
                    out_ints == 0 && out_errors == 1);

    return 0;
}

