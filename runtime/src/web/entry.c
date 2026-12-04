/*
The WebAssembly module's entry points, called from JavaScript (garo.mjs).

The page writes a program's UTF-8 bytes into memory from garo_alloc, calls garo_eval_utf8, and
reads the result through the garo_result_* functions before freeing it. A result is the
`Except String String` that Web.lean's garo_eval returns, so a host never tells a value from an
error by its text.
*/
#include <lean/lean.h>
#include <stdlib.h>

#define GARO_EXPORT __attribute__((visibility("default")))

lean_object *initialize_garo_Web(uint8_t builtin);
lean_object *garo_eval(lean_object *src);
void lean_io_mark_end_initialization(void);

static int initialized = 0;

/* Runs every module's initializer once (Init's and Garo's top-level constants). Returns 0 on
   success. NOTE: calling it again is a no-op, so a page may call it before every use. */
GARO_EXPORT int garo_init(void) {
  if (initialized) return 0;
  lean_object *res = initialize_garo_Web(1);
  if (!lean_io_result_is_ok(res)) return 1;
  lean_dec_ref(res);
  lean_io_mark_end_initialization();
  initialized = 1;
  return 0;
}

GARO_EXPORT void *garo_alloc(size_t n) { return malloc(n); }

GARO_EXPORT void garo_free(void *p) { free(p); }

/* Evaluates `len` bytes of UTF-8 source. The caller keeps ownership of `src`. */
GARO_EXPORT lean_object *garo_eval_utf8(char const *src, size_t len) {
  return garo_eval(lean_mk_string_from_bytes(src, len));
}

/* Except's constructors are error (0) and ok (1); both hold the text in field 0. */
GARO_EXPORT int garo_result_is_ok(lean_object *r) { return lean_obj_tag(r) == 1; }

/* The result's text as NUL-terminated UTF-8, owned by the result. */
GARO_EXPORT char const *garo_result_text(lean_object *r) { return lean_string_cstr(lean_ctor_get(r, 0)); }

GARO_EXPORT size_t garo_result_size(lean_object *r) { return lean_string_size(lean_ctor_get(r, 0)) - 1; }

GARO_EXPORT void garo_result_free(lean_object *r) { lean_dec(r); }
