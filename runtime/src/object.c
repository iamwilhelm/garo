/*
Object memory: allocation, freeing, reference counts that reach zero, persistent objects, and
once-cells. Behavior follows Lean v4.36.0's src/runtime/object.cpp built without mimalloc.

NOTE: two allocation layouts coexist, as in Lean. A constructor, thunk, ref, external or big
number is a "small object": lean.h allocates it with malloc and a size word in front
(lean_alloc_small_object), and lean_free_small_object frees from that word. An array, scalar
array, string or closure comes from lean_alloc_object with no size word. lean_free_object picks
the right free from the object's tag, so the two must never be mixed up.
*/
#include "garort.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* lean.h frees small objects with C23's free_sized; the C libraries Zig ships may not have it.
   NOTE: freeing the size word's address is all free_sized does here. */
static void free_small(lean_object *o) { free((size_t *)o - 1); }

lean_object *lean_alloc_object(size_t sz) {
  void *r = malloc(sz);
  if (r == NULL) lean_internal_panic_out_of_memory();
  return (lean_object *)r;
}

void lean_free_object(lean_object *o) {
  switch (lean_ptr_tag(o)) {
  case LeanArray:
  case LeanScalarArray:
  case LeanString:
  case LeanClosure:
    free(o);
    return;
  default:
    free_small(o);
    return;
  }
}

/* Lean counts allocations as "heartbeats" to time out the elaborator; nothing here reads them. */
void lean_inc_heartbeat(void) {}

/* The deletion worklist: objects whose count reached zero and whose children are still to be
   released. NOTE: Lean threads this list through the dead objects' headers, which assumes
   48-bit pointers on 64-bit machines; a separate stack has no such assumption. It is global
   because deletion never re-enters Lean code (an external's finalizer is plain C). */
static lean_object **g_todo = NULL;
static size_t g_todo_size = 0;
static size_t g_todo_cap = 0;

static void todo_push(lean_object *o) {
  if (g_todo_size == g_todo_cap) {
    size_t cap = g_todo_cap ? 2 * g_todo_cap : 256;
    lean_object **p = (lean_object **)realloc(g_todo, cap * sizeof(lean_object *));
    if (p == NULL) lean_internal_panic_out_of_memory();
    g_todo = p;
    g_todo_cap = cap;
  }
  g_todo[g_todo_size++] = o;
}

/* Drops one reference held by an object being deleted. */
static void dec_child(lean_object *o) {
  if (lean_is_scalar(o)) return;
  int rc = lean_internal_get_rc(o);
  if (rc > 1) {
    lean_internal_sub_rc(o, 1);
  } else if (rc == 1) {
    todo_push(o);
  } else if (lean_is_never_freed(o)) {
    return;
  } else {
    /* A thread-shared count runs negative toward zero; -1 is the last reference. */
    lean_internal_set_rc(o, rc + 1);
    if (rc == -1) todo_push(o);
  }
}

static void del_one(lean_object *o) {
  uint8_t tag = lean_ptr_tag(o);
  if (tag <= LeanMaxCtorTag) {
    lean_object **it = lean_ctor_obj_cptr(o);
    for (unsigned i = 0, n = lean_ctor_num_objs(o); i < n; i++) dec_child(it[i]);
    free_small(o);
    return;
  }
  switch (tag) {
  case LeanClosure: {
    lean_object **it = lean_closure_arg_cptr(o);
    for (unsigned i = 0, n = lean_closure_num_fixed(o); i < n; i++) dec_child(it[i]);
    free(o);
    return;
  }
  case LeanArray: {
    lean_object **it = lean_array_cptr(o);
    for (size_t i = 0, n = lean_array_size(o); i < n; i++) dec_child(it[i]);
    free(o);
    return;
  }
  case LeanScalarArray:
  case LeanString:
    free(o);
    return;
  case LeanMPZ:
    free_small(o);
    return;
  case LeanThunk: {
    lean_thunk_object *t = lean_to_thunk(o);
    if (t->m_closure) dec_child(t->m_closure);
    if (t->m_value) dec_child(t->m_value);
    free_small(o);
    return;
  }
  case LeanRef:
    if (lean_to_ref(o)->m_value) dec_child(lean_to_ref(o)->m_value);
    free_small(o);
    return;
  case LeanExternal:
    lean_to_external(o)->m_class->m_finalize(lean_to_external(o)->m_data);
    free_small(o);
    return;
  default:
    /* Tasks and promises need Lean's task manager, which this runtime does not have. */
    lean_internal_panic("garort: freeing a task or promise, which this runtime never creates");
  }
}

void lean_dec_ref_cold(lean_object *o) {
  int rc = lean_internal_get_rc(o);
  if (rc != 1) {
    if (lean_is_never_freed(o)) return;
    lean_internal_set_rc(o, rc + 1);
    if (rc != -1) return;
  }
  size_t base = g_todo_size;
  del_one(o);
  while (g_todo_size > base) del_one(g_todo[--g_todo_size]);
}

/* Marks `o` and everything it reaches as persistent (count 0): never counted, never freed.
   Module initializers do this to the values of top-level constants. */
void lean_mark_persistent(lean_object *root) {
  size_t base = g_todo_size;
  todo_push(root);
  while (g_todo_size > base) {
    lean_object *o = g_todo[--g_todo_size];
    if (lean_is_scalar(o) || !lean_has_rc(o)) continue;
    lean_internal_set_rc(o, 0);
    uint8_t tag = lean_ptr_tag(o);
    if (tag <= LeanMaxCtorTag) {
      lean_object **it = lean_ctor_obj_cptr(o);
      for (unsigned i = 0, n = lean_ctor_num_objs(o); i < n; i++) todo_push(it[i]);
      continue;
    }
    switch (tag) {
    case LeanClosure: {
      lean_object **it = lean_closure_arg_cptr(o);
      for (unsigned i = 0, n = lean_closure_num_fixed(o); i < n; i++) todo_push(it[i]);
      break;
    }
    case LeanArray: {
      lean_object **it = lean_array_cptr(o);
      for (size_t i = 0, n = lean_array_size(o); i < n; i++) todo_push(it[i]);
      break;
    }
    case LeanThunk:
      if (lean_to_thunk(o)->m_closure) todo_push(lean_to_thunk(o)->m_closure);
      if (lean_to_thunk(o)->m_value) todo_push(lean_to_thunk(o)->m_value);
      break;
    case LeanRef:
      if (lean_to_ref(o)->m_value) todo_push(lean_to_ref(o)->m_value);
      break;
    default:
      /* Scalar arrays, strings, big numbers and externals hold no Lean objects here. */
      break;
    }
  }
}

/* External objects (native file handles) */

lean_external_class *lean_register_external_class(lean_external_finalize_proc finalize, lean_external_foreach_proc foreach) {
  lean_external_class *c = (lean_external_class *)malloc(sizeof(lean_external_class));
  if (c == NULL) lean_internal_panic_out_of_memory();
  c->m_finalize = finalize;
  c->m_foreach = foreach;
  return c;
}

/* ST.Ref (io.cpp: lean_st_mk_ref) */

lean_obj_res lean_st_mk_ref(lean_obj_arg a) {
  lean_ref_object *o = (lean_ref_object *)lean_alloc_small_object(sizeof(lean_ref_object));
  lean_set_st_header((lean_object *)o, LeanRef, 0);
  o->m_value = a;
  return (lean_object *)o;
}

/* Once-cells: a top-level constant computed on first use. An object constant becomes
   persistent, as its initializer would have made it. NOTE: single-threaded, so no lock. */

lean_object *lean_obj_once_cold(lean_object **loc, lean_once_cell_t *tok, lean_object *(*init)(void)) {
  if (tok->state != 1) {
    *loc = init();
    lean_mark_persistent(*loc);
    tok->state = 1;
  }
  return *loc;
}

#define SCALAR_ONCE(name, type)                                                    \
  type name(type *loc, lean_once_cell_t *tok, type (*init)(void)) {                \
    if (tok->state != 1) {                                                         \
      *loc = init();                                                               \
      tok->state = 1;                                                              \
    }                                                                              \
    return *loc;                                                                   \
  }

SCALAR_ONCE(lean_uint8_once_cold, uint8_t)
SCALAR_ONCE(lean_uint16_once_cold, uint16_t)
SCALAR_ONCE(lean_uint32_once_cold, uint32_t)
SCALAR_ONCE(lean_uint64_once_cold, uint64_t)
SCALAR_ONCE(lean_usize_once_cold, size_t)
SCALAR_ONCE(lean_float_once_cold, double)
SCALAR_ONCE(lean_float32_once_cold, float)

/* Panics (object.cpp). A panic prints its message and returns the default value, as Lean's
   does unless LEAN_ABORT_ON_PANIC is set; an internal panic is unrecoverable. */

void garort_eprintln(char const *msg, size_t n) {
  fwrite(msg, 1, n, stderr);
  fputc('\n', stderr);
  fflush(stderr);
}

lean_object *lean_panic_fn(lean_object *default_val, lean_object *msg) {
  garort_eprintln(lean_string_cstr(msg), lean_string_size(msg) - 1);
  lean_dec(msg);
  return default_val;
}

lean_object *lean_panic_fn_borrowed(b_lean_obj_arg default_val, lean_object *msg) {
  lean_inc(default_val);
  return lean_panic_fn(default_val, msg);
}

void lean_internal_panic(char const *msg) {
  fprintf(stderr, "INTERNAL PANIC: %s\n", msg);
  fflush(stderr);
  exit(1);
}

void lean_internal_panic_out_of_memory(void) { lean_internal_panic("out of memory"); }

void lean_internal_panic_unreachable(void) { lean_internal_panic("unreachable code has been reached"); }

void lean_internal_panic_rc_overflow(void) { lean_internal_panic("reference counter overflowed"); }

void lean_internal_panic_overflow(void) { lean_internal_panic("integer overflow in runtime computation"); }

/* lean.h's own `assert`, on in a --checked build (debug.cpp). */
void lean_notify_assert(char const *file_name, int line, char const *condition) {
  fprintf(stderr, "LEAN ASSERTION VIOLATION\nFile: %s\nLine: %d\n%s\n", file_name, line, condition);
  fflush(stderr);
  abort();
}
