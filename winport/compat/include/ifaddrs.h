// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// <ifaddrs.h> getifaddrs/freeifaddrs on GetAdaptersAddresses: one entry per unicast address of each
// network adapter, named by the adapter's friendly name (UTF-8). Flags: IFF_UP/IFF_RUNNING when the
// adapter is up, IFF_LOOPBACK for the loopback adapter, IFF_MULTICAST unless the adapter refuses
// multicast, IFF_BROADCAST for IPv4 on adapters that are not loopback, tunnel or point-to-point.
// Netmasks and broadcast addresses are not filled in.
#pragma once
#include "winport_win32.h"
#include "net/if.h"
#include "sys/socket.h"
#include <iphlpapi.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>

#include <memory>

#pragma comment(lib, "iphlpapi.lib")

struct ifaddrs {
    struct ifaddrs* ifa_next;
    char* ifa_name;
    unsigned int ifa_flags;
    struct sockaddr* ifa_addr;
    struct sockaddr* ifa_netmask;
    union {
        struct sockaddr* ifu_broadaddr;
        struct sockaddr* ifu_dstaddr;
    } ifa_ifu;
    void* ifa_data;
};

// every entry is one calloc block (the entry, its address and its name), freed one by one
inline void freeifaddrs(struct ifaddrs* list)
{
    while (list) {
        struct ifaddrs* next = list->ifa_next;
        free(list);
        list = next;
    }
}

inline int getifaddrs(struct ifaddrs** out)
{
    *out = nullptr;
    constexpr ULONG flags = GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER;
    ULONG size = 16 * 1024;
    std::unique_ptr<char[]> buf;
    ULONG rc = ERROR_BUFFER_OVERFLOW;
    for (int attempt = 0; attempt < 3 && rc == ERROR_BUFFER_OVERFLOW; ++attempt) {
        buf.reset(new char[size]); // size is updated to the size needed on overflow
        rc = ::GetAdaptersAddresses(AF_UNSPEC, flags, nullptr, reinterpret_cast<IP_ADAPTER_ADDRESSES*>(buf.get()),
                                    &size);
    }
    if (rc != NO_ERROR) {
        errno = ENOMEM;
        return -1;
    }

    struct ifaddrs* head = nullptr;
    struct ifaddrs** tail = &head;
    for (const IP_ADAPTER_ADDRESSES* a = reinterpret_cast<const IP_ADAPTER_ADDRESSES*>(buf.get()); a; a = a->Next) {
        char name[256];
        if (!::WideCharToMultiByte(CP_UTF8, 0, a->FriendlyName, -1, name, sizeof(name), nullptr, nullptr)) {
            name[0] = '\0';
        }
        const size_t nameSize = strlen(name) + 1;
        unsigned int ifFlags = (a->OperStatus == IfOperStatusUp) ? (IFF_UP | IFF_RUNNING) : 0;
        if (!(a->Flags & IP_ADAPTER_NO_MULTICAST)) ifFlags |= IFF_MULTICAST;
        const bool loopback = a->IfType == IF_TYPE_SOFTWARE_LOOPBACK;
        if (loopback) ifFlags |= IFF_LOOPBACK;
        const bool canBroadcast = !loopback && a->IfType != IF_TYPE_TUNNEL && a->IfType != IF_TYPE_PPP;

        for (const IP_ADAPTER_UNICAST_ADDRESS* u = a->FirstUnicastAddress; u; u = u->Next) {
            const size_t addrSize = static_cast<size_t>(u->Address.iSockaddrLength);
            char* block = static_cast<char*>(calloc(1, sizeof(struct ifaddrs) + addrSize + nameSize));
            if (!block) {
                freeifaddrs(head);
                errno = ENOMEM;
                return -1;
            }
            struct ifaddrs* entry = reinterpret_cast<struct ifaddrs*>(block);
            entry->ifa_addr = reinterpret_cast<struct sockaddr*>(block + sizeof(struct ifaddrs));
            memcpy(entry->ifa_addr, u->Address.lpSockaddr, addrSize);
            entry->ifa_name = block + sizeof(struct ifaddrs) + addrSize;
            memcpy(entry->ifa_name, name, nameSize);
            entry->ifa_flags = ifFlags;
            if (canBroadcast && entry->ifa_addr->sa_family == AF_INET) entry->ifa_flags |= IFF_BROADCAST;
            *tail = entry;
            tail = &entry->ifa_next;
        }
    }
    *out = head;
    return 0;
}
