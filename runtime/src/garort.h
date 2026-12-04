/*
Internal declarations shared by the runtime's files.

The runtime supplies, in plain C, the Lean runtime functions that Garo's compiled code calls
(./lean-dep-probe.py lists them). Each function keeps the behavior of Lean v4.36.0's own
runtime (src/runtime in the Lean repository, Apache License 2.0; see LICENSE-LEAN), which the
comments cite by file. Lean's runtime is C++ and also carries threads, tasks, libuv and GMP;
none of that is here, because the evaluator never reaches it.

NOTE: everything is single-threaded. No object is ever marked multi-threaded, so reference
counts are plain integers, and a once-cell needs no lock.
*/
#pragma once
#include <lean/lean.h>
#include <stddef.h>
#include <stdint.h>

/* Objects (object.c) */

/* A string from bytes the caller has checked to be valid UTF-8, with `len` code points. */
lean_object *garort_mk_string_unchecked(char const *s, size_t sz, size_t len);

/* A string from bytes the caller has checked to be valid UTF-8; counts its code points. */
lean_object *garort_mk_string_valid(char const *s, size_t sz);

/* Writes a line to the process's standard error, bypassing Lean's streams. */
void garort_eprintln(char const *msg, size_t n);

/* Scalar arrays (string.c) */

/* `a` exclusive and with room for at least `min_size` elements; consumes `a`. When `exact` is
   false, a reallocation leaves room to grow. */
lean_object *garort_sarray_ensure_capacity(lean_object *a, size_t min_size, int exact);

/* A Nat argument as a size_t, saturating at SIZE_MAX for a big number. */
static inline size_t garort_nat_to_size_t(b_lean_obj_arg n) {
  return lean_is_scalar(n) ? lean_unbox(n) : SIZE_MAX;
}

/* Native only (native/io.c) */

/* A failed IO result for a C library errno, naming `fname` (borrowed) when it is not NULL. */
lean_object *garort_io_errno(int errnum, b_lean_obj_arg fname);

/* An IO.FS.Handle over an open FILE *, closed when the handle is freed. NOTE: `void *` keeps
   stdio.h out of this header, which the WebAssembly files share. */
lean_object *garort_wrap_handle(void *fp);

/* Functions compiled from Lean (Init) that the runtime calls back into. */
lean_object *lean_mk_io_user_error(lean_object *str);
lean_object *lean_list_to_array(lean_object *type, lean_object *list);
lean_object *lean_array_to_list_impl(lean_object *type, lean_object *array);
