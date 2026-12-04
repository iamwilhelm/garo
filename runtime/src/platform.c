/*
Startup, platform constants, floats, and randomness (Lean v4.36.0 src/runtime/init_module.cpp,
platform.cpp, io.cpp, object.cpp's Float section).
*/
#include "garort.h"

#include <math.h>
#include <string.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <sys/random.h>
#endif
#if !defined(__wasm__)
#include <signal.h>
#endif

/* The toolchain's git hash, which the build passes from `lean --githash`. */
#ifndef GARORT_LEAN_GITHASH
#define GARORT_LEAN_GITHASH ""
#endif

/* Every module's initializer calls this first, so it runs once per process. NOTE: Lean's
   version also starts the task manager, libuv and the standard streams; here the streams are
   made on first use (native/io.c) and the rest does not exist. */
static int g_runtime_initialized = 0;

void lean_initialize_runtime_module(void) {
  if (g_runtime_initialized) return;
  g_runtime_initialized = 1;
#if !defined(__wasm__)
  /* As in Lean: a write to a closed pipe is an error to report, not a signal that kills. */
  signal(SIGPIPE, SIG_IGN);
#endif
}

static int g_initializing = 1;

void lean_io_mark_end_initialization(void) { g_initializing = 0; }

uint8_t lean_io_initializing(void) { return (uint8_t)g_initializing; }

/* System.Platform. NOTE: WebAssembly here is WASI, not Emscripten, so isEmscripten is false;
   numBits is what decides USize's width, and it follows the pointer size. */

lean_object *lean_system_platform_nbits(lean_object *unit) { return lean_box(sizeof(void *) * 8); }

uint8_t lean_system_platform_windows(lean_object *unit) { return 0; }

uint8_t lean_system_platform_osx(lean_object *unit) {
#if defined(__APPLE__)
  return 1;
#else
  return 0;
#endif
}

uint8_t lean_system_platform_linux(lean_object *unit) {
#if defined(__linux__)
  return 1;
#else
  return 0;
#endif
}

uint8_t lean_system_platform_emscripten(lean_object *unit) { return 0; }

lean_object *lean_get_githash(lean_object *unit) { return lean_mk_string(GARORT_LEAN_GITHASH); }

/* IO.getRandomBytes. WASI's random_get backs getentropy in WebAssembly. */
lean_object *lean_io_get_random_bytes(size_t nbytes) {
  lean_object *r = lean_alloc_sarray(1, nbytes, nbytes);
  uint8_t *dst = lean_sarray_cptr(r);
  /* getentropy fills at most 256 bytes per call. */
  for (size_t done = 0; done < nbytes;) {
    size_t chunk = nbytes - done < 256 ? nbytes - done : 256;
    if (getentropy(dst + done, chunk) != 0) {
      lean_dec(r);
      return lean_io_result_mk_error(lean_mk_io_user_error(lean_mk_string("getentropy failed")));
    }
    done += chunk;
  }
  return lean_io_result_mk_ok(r);
}

/* Floats (object.cpp). NOTE: a NaN read from or written to bits is always the one quiet NaN,
   so NaN payloads, which differ between machines, never reach a Lean value. */

uint8_t lean_float_isnan(double a) { return (uint8_t)isnan(a); }

uint8_t lean_float_isinf(double a) { return (uint8_t)isinf(a); }

double lean_float_of_bits(uint64_t u) {
  double d;
  memcpy(&d, &u, sizeof d);
  return isnan(d) ? (double)NAN : d;
}

uint64_t lean_float_to_bits(double d) {
  if (isnan(d)) return 0x7ff8000000000000ULL;
  uint64_t u;
  memcpy(&u, &d, sizeof u);
  return u;
}

float lean_float32_of_bits(uint32_t u) {
  float f;
  memcpy(&f, &u, sizeof f);
  return isnan(f) ? NAN : f;
}
