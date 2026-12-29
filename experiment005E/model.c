#include <limits.h>
#include <assert.h>
int nondet_int(void);
int main(void){
 _Static_assert(INT_MIN == -2147483647-1 && INT_MAX == 2147483647,"i32");
 int x=nondet_int(), y=nondet_int();
 if(!x || !y || y==1) return 0;
#ifdef FIX
 if(x==INT_MIN && y==-1) return 0;
#endif
#ifdef POLICY
 assert(y!=0 && !(x==INT_MIN && y==-1));
#endif
#ifdef DEFINED
 __CPROVER_assume(!(x==INT_MIN && y==-1));
#endif
 int q=x/y;
#ifdef DEFINED
 assert(q!=x);
#endif
#ifdef COVER
 __CPROVER_cover(x==84 && y==-7 && q==-12);
#endif
 return q==x;
}