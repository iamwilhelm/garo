/*
Files, standard streams, directories and program startup, for the command line (Lean v4.36.0
src/runtime/io.cpp, POSIX paths). Native builds use all of it; the wasi build gets files and
directories from WASI's preopened folders. The browser build has none of this: the evaluator
does no I/O.
*/
#include "../garort.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <mach-o/dyld.h>
#endif

/* Compiled Lean (Init) that builds the values this file returns. */
lean_object *lean_stream_of_handle(lean_object *handle);
lean_object *lean_io_error_to_string(lean_object *err);

/* Errors */

/* The IO.Error for a C library errno, naming `fname` (borrowed, may be NULL). The grouping of
   errno values into IO.Error constructors is Lean's (io.cpp: decode_uv_error_impl).
   NOTE: Lean words the details with libuv's messages; this uses strerror's, so the text of
   an error can differ slightly, while its kind and errno match. */
static lean_object *decode_io_error(int errnum, b_lean_obj_arg fname) {
  lean_object *details = lean_mk_string(strerror(errnum));
  uint32_t e = (uint32_t)errnum;
#define WITH_FILE(plain, file)                                                     \
  do {                                                                             \
    if (fname == NULL) return plain(e, details);                                   \
    lean_inc(fname);                                                               \
    return file(fname, e, details);                                                \
  } while (0)
  switch (errnum) {
  case EINTR:
    if (fname == NULL) return lean_mk_io_error_interrupted(lean_mk_string(""), e, details);
    lean_inc(fname);
    return lean_mk_io_error_interrupted(fname, e, details);
  case ELOOP: case ENAMETOOLONG: case EDESTADDRREQ: case EBADF: case EINVAL: case EILSEQ:
  case ENOTCONN: case ENOTSOCK: case ENOEXEC:
    WITH_FILE(lean_mk_io_error_invalid_argument, lean_mk_io_error_invalid_argument_file);
  case ENOENT:
    if (fname == NULL) return lean_mk_io_error_no_file_or_directory(lean_mk_string(""), e, details);
    lean_inc(fname);
    return lean_mk_io_error_no_file_or_directory(fname, e, details);
  case EACCES: case EROFS: case ECONNABORTED: case EFBIG: case EPERM:
    WITH_FILE(lean_mk_io_error_permission_denied, lean_mk_io_error_permission_denied_file);
  case EMFILE: case ENFILE: case ENOSPC: case E2BIG: case EAGAIN: case EMLINK: case EMSGSIZE:
  case ENOBUFS: case ENOMEM:
    WITH_FILE(lean_mk_io_error_resource_exhausted, lean_mk_io_error_resource_exhausted_file);
  case EISDIR: case ENOTDIR:
    WITH_FILE(lean_mk_io_error_inappropriate_type, lean_mk_io_error_inappropriate_type_file);
  case ENXIO: case EHOSTUNREACH: case ENETUNREACH: case ECONNREFUSED: case ESRCH:
    WITH_FILE(lean_mk_io_error_no_such_thing, lean_mk_io_error_no_such_thing_file);
  case EEXIST: case EISCONN:
    WITH_FILE(lean_mk_io_error_already_exists, lean_mk_io_error_already_exists_file);
  case EIO: return lean_mk_io_error_hardware_fault(e, details);
  case ENOTEMPTY: return lean_mk_io_error_unsatisfied_constraints(e, details);
  case ENOTTY: return lean_mk_io_error_illegal_operation(e, details);
  case ECONNRESET: case ENETDOWN: case EPIPE: return lean_mk_io_error_resource_vanished(e, details);
  case EPROTO: case EPROTONOSUPPORT: case EPROTOTYPE: return lean_mk_io_error_protocol_error(e, details);
  case ETIMEDOUT: return lean_mk_io_error_time_expired(e, details);
  case EADDRINUSE: case EBUSY: case ETXTBSY: return lean_mk_io_error_resource_busy(e, details);
  case EADDRNOTAVAIL: case EAFNOSUPPORT: case ENODEV: case ENOPROTOOPT: case ENOSYS: case ENOTSUP:
  case ERANGE: case ESPIPE: case EXDEV:
    return lean_mk_io_error_unsupported_operation(e, details);
  default: return lean_mk_io_error_other_error(e, details);
  }
#undef WITH_FILE
}

static lean_object *io_errno(int errnum, b_lean_obj_arg fname) {
  return lean_io_result_mk_error(decode_io_error(errnum, fname));
}

lean_object *garort_io_errno(int errnum, b_lean_obj_arg fname) { return io_errno(errnum, fname); }

/* A path for the C library, or NULL when the string holds a NUL byte. */
static char const *c_path(b_lean_obj_arg s) {
  char const *p = lean_string_cstr(s);
  return strlen(p) == lean_string_size(s) - 1 ? p : NULL;
}

static lean_object *embedded_nul(b_lean_obj_arg s) {
  lean_inc(s);
  return lean_io_result_mk_error(lean_mk_io_error_invalid_argument_file(s, EINVAL, lean_mk_string("string contains NUL bytes")));
}

void lean_io_result_show_error(b_lean_obj_arg r) {
  lean_object *err = lean_io_result_get_error(r);
  lean_inc(err);
  lean_object *s = lean_io_error_to_string(err);
  fprintf(stderr, "uncaught exception: %s\n", lean_string_cstr(s));
  lean_dec(s);
}

/* Handles: a FILE * inside an external object, closed when the last reference goes. */

static lean_external_class *g_handle_class = NULL;

static void handle_finalize(void *h) { fclose((FILE *)h); }

static void handle_foreach(void *h, b_lean_obj_arg fn) {}

lean_object *garort_wrap_handle(void *fp) {
  if (g_handle_class == NULL) g_handle_class = lean_register_external_class(handle_finalize, handle_foreach);
  return lean_alloc_external(g_handle_class, fp);
}

static FILE *handle_file(b_lean_obj_arg h) { return (FILE *)lean_get_external_data(h); }

/* Handle.mk (filename : @& String) (mode : FS.Mode) : IO Handle */
lean_object *lean_io_prim_handle_mk(lean_object *filename, uint8_t mode) {
  static int const flags[] = { O_RDONLY, O_WRONLY | O_CREAT | O_TRUNC, O_WRONLY | O_CREAT | O_TRUNC | O_EXCL, O_RDWR,
                               O_WRONLY | O_CREAT | O_APPEND };
  static char const *const fp_modes[] = { "r", "w", "w", "r+", "a" };
  char const *path = c_path(filename);
  if (path == NULL) return embedded_nul(filename);
  int fd = open(path, flags[mode] | O_CLOEXEC, 0666);
  if (fd == -1) return io_errno(errno, filename);
  FILE *fp = fdopen(fd, fp_modes[mode]);
  if (fp == NULL) return io_errno(errno, filename);
  return lean_io_result_mk_ok(garort_wrap_handle(fp));
}

uint8_t lean_io_prim_handle_is_tty(lean_object *h) { return (uint8_t)isatty(fileno(handle_file(h))); }

lean_object *lean_io_prim_handle_flush(lean_object *h) {
  if (fflush(handle_file(h)) != 0) return io_errno(errno, NULL);
  return lean_io_result_mk_ok(lean_box(0));
}

/* Handle.read : (@& Handle) → USize → IO ByteArray. An empty array means end of file. */
lean_object *lean_io_prim_handle_read(lean_object *h, size_t nbytes) {
  FILE *fp = handle_file(h);
  lean_object *r = lean_alloc_sarray(1, 0, nbytes);
  if (nbytes == 0) return lean_io_result_mk_ok(r);
  size_t n = fread(lean_sarray_cptr(r), 1, nbytes, fp);
  if (n == 0) {
    if (!feof(fp)) {
      lean_dec(r);
      return io_errno(errno, NULL);
    }
    /* Clear end of file only once it has been reported, so a terminal can be read again. */
    clearerr(fp);
  }
  lean_sarray_set_size(r, n);
  return lean_io_result_mk_ok(r);
}

lean_object *lean_io_prim_handle_write(lean_object *h, lean_object *buf) {
  size_t n = lean_sarray_size(buf);
  if (fwrite(lean_sarray_cptr(buf), 1, n, handle_file(h)) != n) return io_errno(errno, NULL);
  return lean_io_result_mk_ok(lean_box(0));
}

/* Handle.getLine: through the next newline, kept; "" at end of file. */
lean_object *lean_io_prim_handle_get_line(lean_object *h) {
  FILE *fp = handle_file(h);
  size_t cap = 128, n = 0;
  char *buf = (char *)malloc(cap);
  if (buf == NULL) lean_internal_panic_out_of_memory();
  int c;
  while ((c = getc(fp)) != EOF) {
    if (n == cap) {
      cap *= 2;
      char *p = (char *)realloc(buf, cap);
      if (p == NULL) lean_internal_panic_out_of_memory();
      buf = p;
    }
    buf[n++] = (char)c;
    if (c == '\n') break;
  }
  if (ferror(fp)) {
    free(buf);
    return io_errno(errno, NULL);
  }
  if (feof(fp)) clearerr(fp);
  lean_object *s = lean_mk_string_from_bytes(buf, n);
  free(buf);
  return lean_io_result_mk_ok(s);
}

lean_object *lean_io_prim_handle_put_str(lean_object *h, lean_object *s) {
  size_t n = lean_string_size(s) - 1;
  if (fwrite(lean_string_cstr(s), 1, n, handle_file(h)) != n) return io_errno(errno, NULL);
  return lean_io_result_mk_ok(lean_box(0));
}

/* Standard streams: Lean's IO.FS.Stream records over the C library's three, made on first use
   and persistent from then on. */

static lean_object *stream(lean_object **slot, FILE *fp) {
  if (*slot == NULL) {
    *slot = lean_stream_of_handle(garort_wrap_handle(fp));
    lean_mark_persistent(*slot);
  }
  return *slot;
}

static lean_object *g_stdin = NULL, *g_stdout = NULL, *g_stderr = NULL;

lean_object *lean_get_stdin(void) { return stream(&g_stdin, stdin); }

lean_object *lean_get_stdout(void) { return stream(&g_stdout, stdout); }

lean_object *lean_get_stderr(void) { return stream(&g_stderr, stderr); }

/* The file system */

/* System.FilePath.readDir: every entry but . and .., as { root, fileName }. */
lean_object *lean_io_read_dir(lean_object *dirname) {
  char const *path = c_path(dirname);
  if (path == NULL) return embedded_nul(dirname);
  DIR *dp = opendir(path);
  if (dp == NULL) return io_errno(errno, dirname);
  lean_object *arr = lean_mk_empty_array();
  struct dirent *entry;
  while ((entry = readdir(dp)) != NULL) {
    if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0) continue;
    lean_object *e = lean_alloc_ctor(0, 2, 0);
    lean_inc(dirname);
    lean_ctor_set(e, 0, dirname);
    lean_ctor_set(e, 1, lean_mk_string(entry->d_name));
    arr = lean_array_push(arr, e);
  }
  closedir(dp);
  return lean_io_result_mk_ok(arr);
}

static lean_object *system_time(int64_t sec, long nsec) {
  lean_object *o = lean_alloc_ctor(0, 1, sizeof(uint32_t));
  lean_ctor_set(o, 0, lean_int64_to_int(sec));
  lean_ctor_set_uint32(o, sizeof(lean_object *), (uint32_t)nsec);
  return o;
}

/* System.FilePath.metadata: { accessed, modified, byteSize, numLinks, type }, following
   symbolic links. FileType's constructors: dir, file, symlink, other. */
lean_object *lean_io_metadata(lean_object *filename) {
  char const *path = c_path(filename);
  if (path == NULL) return embedded_nul(filename);
  struct stat st;
  if (stat(path, &st) != 0) return io_errno(errno, filename);
#if defined(__APPLE__)
  struct timespec atime = st.st_atimespec, mtime = st.st_mtimespec;
#else
  struct timespec atime = st.st_atim, mtime = st.st_mtim;
#endif
  lean_object *m = lean_alloc_ctor(0, 2, 2 * sizeof(uint64_t) + sizeof(uint8_t));
  lean_ctor_set(m, 0, system_time(atime.tv_sec, atime.tv_nsec));
  lean_ctor_set(m, 1, system_time(mtime.tv_sec, mtime.tv_nsec));
  lean_ctor_set_uint64(m, 2 * sizeof(lean_object *), (uint64_t)st.st_size);
  lean_ctor_set_uint64(m, 2 * sizeof(lean_object *) + sizeof(uint64_t), (uint64_t)st.st_nlink);
  uint8_t type = S_ISDIR(st.st_mode) ? 0 : S_ISREG(st.st_mode) ? 1 : S_ISLNK(st.st_mode) ? 2 : 3;
  lean_ctor_set_uint8(m, 2 * sizeof(lean_object *) + 2 * sizeof(uint64_t), type);
  return lean_io_result_mk_ok(m);
}

/* IO.appPath: this executable's absolute path, symbolic links resolved. WASI has no notion of
   one. */
lean_object *lean_io_app_path(void) {
  char resolved[PATH_MAX];
#if defined(__APPLE__)
  char raw[PATH_MAX];
  uint32_t size = sizeof raw;
  int ok = _NSGetExecutablePath(raw, &size) == 0 && realpath(raw, resolved) != NULL;
#elif defined(__linux__)
  ssize_t n = readlink("/proc/self/exe", resolved, sizeof resolved - 1);
  if (n >= 0) resolved[n] = 0;
  int ok = n >= 0;
#else
  int ok = 0;
#endif
  if (!ok) return lean_io_result_mk_error(lean_mk_io_user_error(lean_mk_string("failed to locate application")));
  return lean_io_result_mk_ok(lean_mk_string(resolved));
}

/* Program startup, called by the generated `main`. NOTE: Lean runs `main` under a task manager
   for Task and IO.asTask; this runtime has no tasks, so `main` runs directly. */

char **lean_setup_args(int argc, char **argv) { return argv; }

lean_object *lean_run_main(lean_object *(*main_fn)(int, char **), int argc, char **argv) { return main_fn(argc, argv); }

void lean_init_task_manager(void) {}

void lean_finalize_task_manager(void) {}
