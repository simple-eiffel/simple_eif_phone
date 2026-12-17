# iOS spike 01: Eiffel on a thread the collector did not start

MACMINI, 2026-12-17, macOS 27.2.1 arm64, gec from gobo-26.10, Apple clang (Command Line Tools).
Run on the Mac first, because Xcode and the iPhoneOS SDK are not installed yet (port-coordination #93).

## The question

UIKit owns the main thread, so the iPadOS shell has to start Eiffel's `GE_main` on a
second thread, the way Android's native_app_glue does. What does Boehm GC need for that?

## What gec gives

- `probe_1.c` builds Boehm itself with `GC_THREADS`, `PARALLEL_MARK`, `THREAD_LOCAL_ALLOC`;
  `__APPLE__` sets `GE_MACOS` (also true for iOS) and `FORCE_DESC_CATCH_EXCEPTION_RAISE`.
- `GE_init_gc()` is `GC_INIT(); GC_allow_register_threads()` on Darwin arm64 (no incremental
  mode). Only gec's own `main` calls it. The Android glue calls `GE_main` directly and never
  calls it.
- gec's `main` is in the generated C. The shell renames it away with `-Dmain=GE_c_main` on the
  big C file (the 9 `main` tokens there are that function, its WinMain caller and comments).

## Result

The probe keeps 100,000 strings, makes 5,000,000 short-lived ones, then checks every kept
string. `./build_host.sh` builds both ways:

```
== plain
   1 host: Eiffel thread joined
   1 probe: kept 100000, damaged 0, collections 415, heap MB 15
exit 0
== register
   1 host: Eiffel thread joined
   1 probe: kept 100000, damaged 0, collections 417, heap MB 15
   1 Started 9 mark helper threads
exit 0
```

- **plain** (Android's way): the shell creates the thread with plain `pthread_create` and no
  `GC_INIT`. The collector starts on Eiffel's first allocation and takes that thread as its own.
- **register**: `GC_INIT` and `GC_allow_register_threads` on the first thread, then `gc.h`'s
  `pthread_create` (that is, `GC_pthread_create`) registers the new thread.

A trap I hit: with `gc.h` included, `pthread_create` is already `GC_pthread_create`. Calling
`GC_register_my_thread` and `GC_unregister_my_thread` by hand on top of that unregistered the
thread twice and crashed on thread exit (SIGSEGV in `GC_unregister_my_thread_inner`, from
`GC_thread_exit_proc`).

## Choice for the iPadOS shell

**plain**, as on Android: no `-D` settings beyond gec's own, no `GC_INIT` on the UIKit thread,
and Eiffel started with plain `pthread_create` (a big stack, 16 MB here). The UIKit main
thread then stays unknown to the collector, so a collection never stops it. The same rule
as Android follows from that: the UI thread touches only the mailbox in `sephone.h` and never
holds or allocates Eiffel objects.

Still to prove on the iPad itself (step 1 proper): the same probe signed and installed, with
its output in the device log.
