#include <assert.h>
int nondet_int(void);
static int count, error, wrong;
void printIntLine(int x) { if(x != (count == 0)) wrong=1; ++count; }
void printLine(const char *s) { error=1; }
#ifdef EXPLICIT
#define CHECK(i) assert((i)>=0 && (i)<10)
#elif defined(COVER)
#define CHECK(i) __CPROVER_cover((i)==0)
#else
#define CHECK(i) ((void)0)
#endif
#include "subject.c"
int main(void) {
 int d=nondet_int();
 select_slot(d);
#ifdef COVER
 __CPROVER_cover(d==0 && count==10 && !error && !wrong);
#endif
 return 0;
}
