// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Extends the CRT <signal.h> (via #include_next) with the POSIX names MoonRay uses. The CRT only
// knows SIGINT/SIGILL/SIGFPE/SIGSEGV/SIGTERM/SIGABRT and ABORTS on any other number passed to
// signal(), so signal() is wrapped to ignore POSIX-only signals (SIGPIPE, SIGHUP, ...), which do not
// occur on Windows anyway. kill() maps to TerminateProcess / an existence check.
#pragma once
#include_next <signal.h>
#include "winport_prelude.h"
#include "winport_win32.h"
#include <errno.h>

#ifndef SIGHUP
#define SIGHUP 1
#define SIGQUIT 3
#define SIGKILL 9
#define SIGUSR1 10
#define SIGUSR2 12
#define SIGPIPE 13
#define SIGALRM 14
#define SIGCHLD 17
#define SIGCONT 18
#define SIGSTOP 19
#define SIGTSTP 20
#define SIGWINCH 28
#endif

typedef void (*winport_sighandler_t)(int);
inline winport_sighandler_t winport_signal(int sig, winport_sighandler_t handler)
{
    switch (sig) {
    case SIGINT: case SIGILL: case SIGFPE: case SIGSEGV: case SIGTERM: case SIGABRT:
        return signal(sig, handler);
    default:
        return SIG_DFL;
    }
}
#define signal winport_signal

typedef struct { unsigned long long bits; } sigset_t;
inline int sigemptyset(sigset_t* s) { s->bits = 0; return 0; }
inline int sigfillset(sigset_t* s) { s->bits = ~0ull; return 0; }
inline int sigaddset(sigset_t* s, int n) { s->bits |= (1ull << (n & 63)); return 0; }
inline int sigdelset(sigset_t* s, int n) { s->bits &= ~(1ull << (n & 63)); return 0; }
inline int sigismember(const sigset_t* s, int n) { return static_cast<int>((s->bits >> (n & 63)) & 1ull); }

#define SA_RESTART 0x10000000
#define SA_SIGINFO 0x00000004
#define SA_RESETHAND 0x80000000
typedef struct {
    int si_signo;
    int si_errno;
    int si_code;
    pid_t si_pid;
    uid_t si_uid;
    void* si_addr;
    int si_status;
} siginfo_t;
struct sigaction {
    winport_sighandler_t sa_handler;
    void (*sa_sigaction)(int, siginfo_t*, void*);
    sigset_t sa_mask;
    int sa_flags;
};
// SA_SIGINFO handlers run through a trampoline. The CRT also resets a handler to SIG_DFL before
// calling it, where sigaction() keeps it unless SA_RESETHAND, so the trampoline re-installs itself.
namespace winport_sig {
typedef void (*info_handler_t)(int, siginfo_t*, void*);
struct Action { info_handler_t handler; int flags; };
inline Action& action(int sig) { static Action table[64] = {}; return table[sig & 63]; }
inline void trampoline(int sig)
{
    const Action a = action(sig);
    if (!(a.flags & SA_RESETHAND)) signal(sig, trampoline);
    siginfo_t info = {};
    info.si_signo = sig;
    if (a.handler) a.handler(sig, &info, nullptr);
}
} // namespace winport_sig

inline int sigaction(int sig, const struct sigaction* act, struct sigaction* old)
{
    winport_sighandler_t prev = SIG_DFL;
    if (act) {
        const winport_sighandler_t asPlain = reinterpret_cast<winport_sighandler_t>(act->sa_sigaction);
        if ((act->sa_flags & SA_SIGINFO) && act->sa_sigaction && asPlain != SIG_DFL && asPlain != SIG_IGN) {
            winport_sig::action(sig) = {act->sa_sigaction, act->sa_flags};
            prev = winport_signal(sig, winport_sig::trampoline);
        } else {
            prev = winport_signal(sig, (act->sa_flags & SA_SIGINFO) ? asPlain : act->sa_handler);
        }
    }
    if (old) { old->sa_handler = prev; old->sa_sigaction = nullptr; old->sa_flags = 0; sigemptyset(&old->sa_mask); }
    return 0;
}
#define SIG_BLOCK 0
#define SIG_UNBLOCK 1
#define SIG_SETMASK 2
inline int sigprocmask(int, const sigset_t*, sigset_t* old) { if (old) sigemptyset(old); return 0; }
inline int pthread_sigmask(int how, const sigset_t* s, sigset_t* old) { return sigprocmask(how, s, old); }

// POSIX strsignal (declared by <string.h> on Linux; here, where the signal numbers are known)
inline char* strsignal(int sig)
{
    switch (sig) {
    case SIGINT: return const_cast<char*>("Interrupt");
    case SIGILL: return const_cast<char*>("Illegal instruction");
    case SIGFPE: return const_cast<char*>("Floating point exception");
    case SIGSEGV: return const_cast<char*>("Segmentation fault");
    case SIGTERM: return const_cast<char*>("Terminated");
    case SIGABRT: return const_cast<char*>("Aborted");
    case SIGHUP: return const_cast<char*>("Hangup");
    case SIGQUIT: return const_cast<char*>("Quit");
    case SIGKILL: return const_cast<char*>("Killed");
    case SIGPIPE: return const_cast<char*>("Broken pipe");
    default: return const_cast<char*>("Unknown signal");
    }
}

inline int kill(pid_t pid, int sig)
{
    HANDLE h = ::OpenProcess(PROCESS_TERMINATE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, static_cast<DWORD>(pid));
    if (!h) { errno = ESRCH; return -1; }
    int rc = 0;
    if (sig == 0) {
        DWORD code = 0;
        if (!::GetExitCodeProcess(h, &code) || code != STILL_ACTIVE) { errno = ESRCH; rc = -1; }
    } else if (sig == SIGKILL || sig == SIGTERM || sig == SIGINT || sig == SIGQUIT || sig == SIGHUP) {
        // exit code 128 + signal, as a shell reports a process killed by a signal
        if (!::TerminateProcess(h, 128u + static_cast<UINT>(sig))) { errno = EPERM; rc = -1; }
    }
    ::CloseHandle(h);
    return rc;
}
