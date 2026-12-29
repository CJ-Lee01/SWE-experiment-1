#include <assert.h>
#include "subject.c"
unsigned char nondet_id(void);
int main(void){
 unsigned char requester=nondet_id(),owner=nondet_id(),requester_class=nondet_id(),owner_class=nondet_id();
 __CPROVER_assume(requester != owner || requester_class == owner_class);
 _Bool allowed=decide(requester,owner,requester_class,owner_class);
#ifdef POLICY
 assert(allowed == (requester == owner));
#elif defined(COVER)
 __CPROVER_cover(requester==7 && owner==7 && allowed);
 __CPROVER_cover(requester!=owner && requester_class==owner_class);
 __CPROVER_cover(requester!=owner && requester_class!=owner_class && !allowed);
 __CPROVER_cover(requester==2 && owner==7 && requester_class==owner_class && allowed);
#endif
 return 0;
}
