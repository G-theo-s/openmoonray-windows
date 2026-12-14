// Copyright 2026 theo-s | Gramoria
// SPDX-License-Identifier: Apache-2.0
// Extends OpenUSD's <pxr/base/arch/attributes.h> (via #include_next): it declares __declspec(empty_bases) for
// MSVC, which builds USD, but not for clang-cl. Without it TfDenseHashMap and TfDenseHashSet, and so classes
// such as HdSceneIndexBase, are laid out differently here than in the USD libraries.
#pragma once
#include_next <pxr/base/arch/attributes.h>

#if defined(_MSC_VER) && defined(__clang__)
#undef ARCH_EMPTY_BASES
#define ARCH_EMPTY_BASES __declspec(empty_bases)
#endif
