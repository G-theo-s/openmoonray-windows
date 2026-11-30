// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// The pthread subset MoonRay calls directly: create / join, rwlock (SRW locks), thread affinity.
#pragma once
#include "sched.h"
#include "winport_win32.h"
#include <errno.h>
#include <process.h>

#include <memory>

typedef void* pthread_t;
typedef struct { int unused; } pthread_attr_t;
inline pthread_t pthread_self(void) { return ::GetCurrentThread(); }

namespace winport_detail {
struct ThreadStart { void* (*fn)(void*); void* arg; };
inline unsigned __stdcall threadMain(void* p)
{
    const std::unique_ptr<ThreadStart> start(static_cast<ThreadStart*>(p));
    start->fn(start->arg);
    return 0;
}
} // namespace winport_detail

// The thread function's return value is not kept (pthread_join reports nullptr).
inline int pthread_create(pthread_t* thread, const pthread_attr_t*, void* (*fn)(void*), void* arg)
{
    auto start = std::make_unique<winport_detail::ThreadStart>(winport_detail::ThreadStart{fn, arg});
    const uintptr_t h = ::_beginthreadex(nullptr, 0, winport_detail::threadMain, start.get(), 0, nullptr);
    if (!h) return EAGAIN;
    start.release(); // the new thread owns it now
    *thread = reinterpret_cast<pthread_t>(h);
    return 0;
}
inline int pthread_join(pthread_t thread, void** result)
{
    if (::WaitForSingleObject(static_cast<HANDLE>(thread), INFINITE) != WAIT_OBJECT_0) return EINVAL;
    ::CloseHandle(static_cast<HANDLE>(thread));
    if (result) *result = nullptr;
    return 0;
}

typedef struct {
    SRWLOCK lock;
    volatile LONG exclusive;
} pthread_rwlock_t;
#define PTHREAD_RWLOCK_INITIALIZER { SRWLOCK_INIT, 0 }

inline int pthread_rwlock_init(pthread_rwlock_t* l, const void*)
{
    ::InitializeSRWLock(&l->lock);
    l->exclusive = 0;
    return 0;
}
inline int pthread_rwlock_destroy(pthread_rwlock_t*) { return 0; }
inline int pthread_rwlock_rdlock(pthread_rwlock_t* l) { ::AcquireSRWLockShared(&l->lock); return 0; }
inline int pthread_rwlock_tryrdlock(pthread_rwlock_t* l) { return ::TryAcquireSRWLockShared(&l->lock) ? 0 : EBUSY; }
inline int pthread_rwlock_wrlock(pthread_rwlock_t* l)
{
    ::AcquireSRWLockExclusive(&l->lock);
    l->exclusive = 1;
    return 0;
}
inline int pthread_rwlock_trywrlock(pthread_rwlock_t* l)
{
    if (!::TryAcquireSRWLockExclusive(&l->lock)) return EBUSY;
    l->exclusive = 1;
    return 0;
}
inline int pthread_rwlock_unlock(pthread_rwlock_t* l)
{
    if (l->exclusive) {
        l->exclusive = 0;
        ::ReleaseSRWLockExclusive(&l->lock);
    } else {
        ::ReleaseSRWLockShared(&l->lock);
    }
    return 0;
}

inline int pthread_setaffinity_np(pthread_t thread, size_t, const cpu_set_t* set)
{
    return ::SetThreadAffinityMask(static_cast<HANDLE>(thread), static_cast<DWORD_PTR>(set->bits[0])) ? 0 : EINVAL;
}
inline int pthread_getaffinity_np(pthread_t thread, size_t, cpu_set_t* set)
{
    DWORD_PTR proc = 0, sys = 0;
    if (!::GetProcessAffinityMask(::GetCurrentProcess(), &proc, &sys)) return EINVAL;
    // Windows only reads a thread's mask by setting it: set the process mask, then put the old one back
    const DWORD_PTR old = ::SetThreadAffinityMask(static_cast<HANDLE>(thread), proc);
    if (!old) return EINVAL;
    ::SetThreadAffinityMask(static_cast<HANDLE>(thread), old);
    CPU_ZERO(set);
    set->bits[0] = static_cast<unsigned long long>(old);
    return 0;
}
