/*
Child processes, for the native command line (Lean v4.36.0 src/runtime/process.cpp, POSIX
path). The REPL runs `stty` this way to put the terminal in raw mode.
*/
#include "../garort.h"

#include <errno.h>

#if defined(__wasi__)
/* WASI cannot start processes. Spawning fails as an unsupported operation; the REPL's stty
   (../lean/Cli/Terminal.lean) reads that as "no terminal" and answers one line at a time. */
lean_object *lean_io_process_spawn(lean_object *sargs) {
  lean_dec(sargs);
  return garort_io_errno(ENOSYS, NULL);
}

lean_object *lean_io_process_child_wait(lean_object *unit, lean_object *child) { return garort_io_errno(ENOSYS, NULL); }
#else

#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

/* IO.Process.Stdio's constructors. */
enum { STDIO_PIPED = 0, STDIO_INHERIT = 1, STDIO_NULL = 2 };

/* A pipe for one standard stream, or fds of -1 when the stream is inherited or null. */
static int open_pipe(int mode, int fds[2]) {
  fds[0] = fds[1] = -1;
  if (mode != STDIO_PIPED) return 0;
  if (pipe(fds) == -1) return errno;
  fcntl(fds[0], F_SETFD, FD_CLOEXEC);
  fcntl(fds[1], F_SETFD, FD_CLOEXEC);
  return 0;
}

/* In the child: point standard stream `target` at its pipe end or /dev/null. */
static void child_stdio(int mode, int fds[2], int target, int child_end, int read_only) {
  if (mode == STDIO_PIPED) {
    dup2(fds[child_end], target);
    close(fds[1 - child_end]);
  } else if (mode == STDIO_NULL) {
    int fd = open("/dev/null", read_only ? O_RDONLY : O_WRONLY);
    dup2(fd, target);
  }
}

/* In the parent: a handle on our end of a pipe, or box(0) when there is none. */
static lean_object *parent_end(int mode, int fds[2], int parent_end_index, char const *fmode) {
  if (mode != STDIO_PIPED) return lean_box(0);
  close(fds[1 - parent_end_index]);
  return garort_wrap_handle(fdopen(fds[parent_end_index], fmode));
}

/* IO.Process.spawn (args : SpawnArgs) : IO Child. SpawnArgs' fields: stdio config, cmd, args,
   cwd, env, then the scalars inheritEnv and setsid. */
lean_object *lean_io_process_spawn(lean_object *sargs) {
  lean_object *cfg = lean_ctor_get(sargs, 0);
  int modes[3] = { lean_ctor_get_uint8(cfg, 0), lean_ctor_get_uint8(cfg, 1), lean_ctor_get_uint8(cfg, 2) };
  lean_object *cmd = lean_ctor_get(sargs, 1), *argv_arr = lean_ctor_get(sargs, 2);
  lean_object *cwd = lean_ctor_get(sargs, 3), *env = lean_ctor_get(sargs, 4);
  uint8_t inherit_env = lean_ctor_get_uint8(sargs, 5 * sizeof(lean_object *));
  uint8_t do_setsid = lean_ctor_get_uint8(sargs, 5 * sizeof(lean_object *) + 1);
  if (modes[0] == STDIO_INHERIT) fflush(stdout);

  int pipes[3][2], err = 0;
  for (int i = 0; i < 3 && err == 0; i++) err = open_pipe(modes[i], pipes[i]);
  if (err != 0) {
    lean_dec(sargs);
    return garort_io_errno(err, NULL);
  }

  /* Everything the child needs is built before fork: allocating after it is unsafe. */
  size_t argc = lean_array_size(argv_arr);
  char **pargs = (char **)malloc((argc + 2) * sizeof(char *));
  if (pargs == NULL) lean_internal_panic_out_of_memory();
  pargs[0] = (char *)lean_string_cstr(cmd);
  for (size_t i = 0; i < argc; i++) pargs[i + 1] = (char *)lean_string_cstr(lean_array_get_core(argv_arr, i));
  pargs[argc + 1] = NULL;

  pid_t pid = fork();
  if (pid == 0) {
    if (!inherit_env) environ = NULL;
    for (size_t i = 0, n = lean_array_size(env); i < n; i++) {
      lean_object *entry = lean_array_get_core(env, i), *val = lean_ctor_get(entry, 1);
      char const *key = lean_string_cstr(lean_ctor_get(entry, 0));
      if (lean_is_scalar(val))
        unsetenv(key);
      else
        setenv(key, lean_string_cstr(lean_ctor_get(val, 0)), 1);
    }
    child_stdio(modes[0], pipes[0], STDIN_FILENO, 0, 1);
    child_stdio(modes[1], pipes[1], STDOUT_FILENO, 1, 0);
    child_stdio(modes[2], pipes[2], STDERR_FILENO, 1, 0);
    if (!lean_is_scalar(cwd) && chdir(lean_string_cstr(lean_ctor_get(cwd, 0))) < 0) {
      fprintf(stderr, "could not change directory to %s\n", lean_string_cstr(lean_ctor_get(cwd, 0)));
      _exit(-1);
    }
    if (do_setsid) setsid();
    execvp(pargs[0], pargs);
    fprintf(stderr, "could not execute external process '%s'\n", pargs[0]);
    _exit(-1);
  }
  free(pargs);
  if (pid == -1) {
    err = errno;
    for (int i = 0; i < 3; i++)
      for (int j = 0; j < 2; j++)
        if (pipes[i][j] != -1) close(pipes[i][j]);
    lean_dec(sargs);
    return garort_io_errno(err, NULL);
  }

  /* Child: stdin, stdout, stderr handles (or box(0)), then pid and setsid as scalars. */
  lean_object *child = lean_alloc_ctor(0, 3, sizeof(uint32_t) + sizeof(uint8_t));
  lean_ctor_set(child, 0, parent_end(modes[0], pipes[0], 1, "w"));
  lean_ctor_set(child, 1, parent_end(modes[1], pipes[1], 0, "r"));
  lean_ctor_set(child, 2, parent_end(modes[2], pipes[2], 0, "r"));
  lean_ctor_set_uint32(child, 3 * sizeof(lean_object *), (uint32_t)pid);
  lean_ctor_set_uint8(child, 3 * sizeof(lean_object *) + sizeof(uint32_t), do_setsid);
  lean_dec(sargs);
  return lean_io_result_mk_ok(child);
}

/* Child.wait : the exit code, or 128 + the signal that ended it (bash's convention). */
lean_object *lean_io_process_child_wait(lean_object *unit, lean_object *child) {
  pid_t pid = (pid_t)lean_ctor_get_uint32(child, 3 * sizeof(lean_object *));
  int status;
  if (waitpid(pid, &status, 0) == -1) return garort_io_errno(errno, NULL);
  uint32_t code = WIFEXITED(status) ? (uint32_t)WEXITSTATUS(status) : 128 + (uint32_t)WTERMSIG(status);
  return lean_io_result_mk_ok(lean_box_uint32(code));
}
#endif
