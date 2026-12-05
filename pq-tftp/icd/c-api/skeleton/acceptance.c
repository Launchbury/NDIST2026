/*
 * acceptance.c - Skeleton for part F5: every function declared in
 * pqt_acceptance.h, each refusing with PQT_E_UNSUPPORTED.
 *
 * Replace this file with an implementation, in C or in any language that
 * exports these symbols with the C calling convention (07-c-api.md).  The
 * skeleton exists so that a composition links before every part is built,
 * and so that tools/check-c-api.sh can prove the API is complete as declared.
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#include <pqtftp/pqtftp.h>

size_t pqt_accept_state_size(void)
{
    return 0;
}

pqt_status pqt_accept_begin(void *mem, size_t mem_len, const pqt_crypto_ops *ops, const pqt_trust_anchors *anchors, const pqt_device_state *device, pqt_accept **out)
{
    (void)mem;
    (void)mem_len;
    (void)ops;
    (void)anchors;
    (void)device;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_accept_absorb(pqt_accept *a, pqt_bytes chunk)
{
    (void)a;
    (void)chunk;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_accept_finish(pqt_accept *a, pqt_flag transfer_completed, pqt_accept_result *out)
{
    (void)a;
    (void)transfer_completed;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

const pqt_component_info *pqt_acceptance_info(void)
{
    static const pqt_component_info info = {
        "F5", "pqt-acceptance", "skeleton: not implemented",
        { (PQT_API_VERSION_MAJOR << 16) | (PQT_API_VERSION_MINOR << 8) | PQT_API_VERSION_PATCH,
          0u, 1428u, 16u, 67108864u, 1u, 60u, 5u, 8u, 64u, 0u }
    };
    return &info;
}
