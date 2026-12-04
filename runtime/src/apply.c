/*
Applying closures to arguments (Lean v4.36.0 src/runtime/apply.cpp, which is generated).

A closure holds a function pointer, its arity and the arguments fixed so far. Applying it to n
more arguments has three cases: too few (a new closure with more fixed arguments), exactly
enough (call the function), or too many (call with what it takes, then apply the result to the
rest). Lean's generated file unrolls each case per arity; one general path does the same here.

NOTE: closures always point at a function's "boxed" variant, whose parameters are all
`lean_object *`, so one call shape per arity suffices. Above LEAN_CLOSURE_MAX_ARGS (16) the
function takes its arguments as one array. All arguments are owned: the closure and every
argument are consumed.
*/
#include "garort.h"

#include <string.h>

typedef lean_object *obj;

/* Calls `f` with `n` positional arguments. */
static obj call(void *f, unsigned n, obj *as) {
  switch (n) {
  case 1: return ((obj(*)(obj))f)(as[0]);
  case 2: return ((obj(*)(obj, obj))f)(as[0], as[1]);
  case 3: return ((obj(*)(obj, obj, obj))f)(as[0], as[1], as[2]);
  case 4: return ((obj(*)(obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3]);
  case 5: return ((obj(*)(obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4]);
  case 6: return ((obj(*)(obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5]);
  case 7: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6]);
  case 8: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7]);
  case 9: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8]);
  case 10: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9]);
  case 11: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9], as[10]);
  case 12: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9], as[10], as[11]);
  case 13: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9], as[10], as[11], as[12]);
  case 14: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9], as[10], as[11], as[12], as[13]);
  case 15: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9], as[10], as[11], as[12], as[13], as[14]);
  case 16: return ((obj(*)(obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj, obj))f)(as[0], as[1], as[2], as[3], as[4], as[5], as[6], as[7], as[8], as[9], as[10], as[11], as[12], as[13], as[14], as[15]);
  default: return ((obj(*)(obj *))f)(as);
  }
}

/* Moves the closure's fixed arguments into `out` and releases the closure: an exclusive closure
   hands them over and is freed; a shared one keeps them, so they are counted again. */
static void take_fixed(obj f, obj *out) {
  unsigned fixed = lean_closure_num_fixed(f);
  memcpy(out, lean_closure_arg_cptr(f), fixed * sizeof(obj));
  if (lean_is_exclusive(f)) {
    lean_free_object(f);
  } else {
    for (unsigned i = 0; i < fixed; i++) lean_inc(out[i]);
    lean_dec_ref(f);
  }
}

lean_object *lean_apply_m(lean_object *f, unsigned n, lean_object **as) {
  while (1) {
    if (lean_is_scalar(f)) {
      /* An erased proof stands where a function would be: it absorbs its arguments. */
      for (unsigned i = 0; i < n; i++) lean_dec(as[i]);
      return f;
    }
    unsigned arity = lean_closure_arity(f);
    unsigned fixed = lean_closure_num_fixed(f);
    if (fixed + n < arity) {
      obj r = lean_alloc_closure(lean_closure_fun(f), arity, fixed + n);
      take_fixed(f, lean_closure_arg_cptr(r));
      memcpy(lean_closure_arg_cptr(r) + fixed, as, n * sizeof(obj));
      return r;
    }
    unsigned used = arity - fixed;
    obj args[arity];
    void *fn = lean_closure_fun(f);
    take_fixed(f, args);
    memcpy(args + fixed, as, used * sizeof(obj));
    obj r = call(fn, arity, args);
    if (used == n) return r;
    /* Over-applied: the result is a function of the remaining arguments. */
    f = r;
    as += used;
    n -= used;
  }
}

lean_object *lean_apply_n(lean_object *f, unsigned n, lean_object **as) { return lean_apply_m(f, n, as); }

lean_object *lean_apply_1(lean_object *f, lean_object *a1) {
  obj as[] = { a1 };
  return lean_apply_m(f, 1, as);
}

lean_object *lean_apply_2(lean_object *f, lean_object *a1, lean_object *a2) {
  obj as[] = { a1, a2 };
  return lean_apply_m(f, 2, as);
}

lean_object *lean_apply_3(lean_object *f, lean_object *a1, lean_object *a2, lean_object *a3) {
  obj as[] = { a1, a2, a3 };
  return lean_apply_m(f, 3, as);
}

lean_object *lean_apply_4(lean_object *f, lean_object *a1, lean_object *a2, lean_object *a3, lean_object *a4) {
  obj as[] = { a1, a2, a3, a4 };
  return lean_apply_m(f, 4, as);
}

lean_object *lean_apply_5(lean_object *f, lean_object *a1, lean_object *a2, lean_object *a3, lean_object *a4, lean_object *a5) {
  obj as[] = { a1, a2, a3, a4, a5 };
  return lean_apply_m(f, 5, as);
}

lean_object *lean_apply_6(lean_object *f, lean_object *a1, lean_object *a2, lean_object *a3, lean_object *a4, lean_object *a5, lean_object *a6) {
  obj as[] = { a1, a2, a3, a4, a5, a6 };
  return lean_apply_m(f, 6, as);
}

lean_object *lean_apply_7(lean_object *f, lean_object *a1, lean_object *a2, lean_object *a3, lean_object *a4, lean_object *a5, lean_object *a6, lean_object *a7) {
  obj as[] = { a1, a2, a3, a4, a5, a6, a7 };
  return lean_apply_m(f, 7, as);
}

lean_object *lean_apply_8(lean_object *f, lean_object *a1, lean_object *a2, lean_object *a3, lean_object *a4, lean_object *a5, lean_object *a6, lean_object *a7, lean_object *a8) {
  obj as[] = { a1, a2, a3, a4, a5, a6, a7, a8 };
  return lean_apply_m(f, 8, as);
}
