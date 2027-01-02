#define exp012_rewrite exp012_upstream_parent
#include "target.c"
#undef exp012_rewrite
#define exp012_rewrite exp012_implementor_model
#include "impl.c"
#undef exp012_rewrite
#include "equivalence_check.c"
