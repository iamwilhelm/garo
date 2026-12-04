/*
Configuration for lean.h when built against this package's runtime. It replaces the toolchain's
lean/config.h: the build puts this directory first on the include path, and lean.h and
lean/version.h still come from the toolchain.
*/
#pragma once
#include <lean/version.h>

/* NOTE: no LEAN_MIMALLOC. Without it, lean.h allocates every small object with malloc and keeps
   its size in the word before the object, and frees with free_sized. The runtime's own
   allocations (src/object.c) use the same layout, so one free path serves every object. */
#define LEAN_IS_STAGE0 0

/* NOTE: generated C writes 8-byte scalars into static objects as pointer-sized literals. With
   4-byte pointers each takes two slots, and lean.h splits it only under LEAN_EMSCRIPTEN, named
   for Lean's one 32-bit build. It has no other effect in lean.h. */
#if defined(__SIZEOF_POINTER__) && __SIZEOF_POINTER__ == 4
#define LEAN_EMSCRIPTEN
#endif
