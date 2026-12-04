/*
Arrays of objects (Lean v4.36.0 src/runtime/object.cpp, Arrays section).

lean.h does reads and in-place updates inline; it calls here to grow an array, to copy a shared
one before writing to it, and to convert to and from lists.
*/
#include "garort.h"

#include <string.h>

/* A copy of `a` (consumed), with doubled room when `expand`. An exclusive array hands its
   elements over; a shared one keeps them, so they are counted again. */
static lean_object *copy_expand(lean_object *a, int expand) {
  size_t sz = lean_array_size(a), cap = lean_array_capacity(a);
  if (expand) cap = (cap + 1) * 2;
  lean_object *r = lean_alloc_array(sz, cap);
  lean_object **src = lean_array_cptr(a), **dst = lean_array_cptr(r);
  memcpy(dst, src, sz * sizeof(lean_object *));
  if (lean_is_exclusive(a)) {
    lean_free_object(a);
  } else {
    for (size_t i = 0; i < sz; i++) lean_inc(dst[i]);
    lean_dec(a);
  }
  return r;
}

/* NOTE: Lean's version may abort here when an array marked by Array.markLinear is copied and
   LEAN_ABORT_ON_NONLINEAR is set, a debugging aid this runtime leaves out. */
lean_obj_res lean_copy_expand_array_nonlinear(lean_obj_arg a, bool expand) { return copy_expand(a, expand); }

lean_object *lean_array_push(lean_obj_arg a, lean_obj_arg v) {
  lean_object *r;
  if (lean_is_exclusive(a))
    r = lean_array_capacity(a) > lean_array_size(a) ? a : copy_expand(a, 1);
  else
    r = copy_expand(a, lean_array_capacity(a) < 2 * lean_array_size(a) + 1);
  lean_array_object *o = lean_to_array(r);
  o->m_data[o->m_size++] = v;
  return r;
}

/* List ↔ Array are compiled Lean (Init's List.toArrayImpl and Array.toListImpl). */
lean_object *lean_array_mk(lean_obj_arg l) { return lean_list_to_array(lean_box(0), l); }

lean_object *lean_array_to_list(lean_obj_arg a) { return lean_array_to_list_impl(lean_box(0), a); }

lean_obj_res lean_array_get_panic(lean_obj_arg def_val) {
  return lean_panic_fn(def_val, garort_mk_string_unchecked("Error: index out of bounds", 26, 26));
}
