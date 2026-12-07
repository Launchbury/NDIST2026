/*
 * integrity.c - Skeleton for part F4: every function declared in
 * pqt_integrity.h, each refusing with PQT_E_UNSUPPORTED.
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

size_t pqt_integ_state_size(void)
{
    return 0;
}

pqt_status pqt_integ_init(void *mem, size_t mem_len, const pqt_crypto_ops *ops, const pqt_xfer_keys *keys, uint8_t auth_failure_max, pqt_integ **out)
{
    (void)mem;
    (void)mem_len;
    (void)ops;
    (void)keys;
    (void)auth_failure_max;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_integ_wrap(pqt_integ *g, const pqt_packet *plain, pqt_packet *wrapped)
{
    (void)g;
    (void)plain;
    (void)wrapped;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_integ_unwrap(pqt_integ *g, const pqt_packet *received, pqt_packet *plain, pqt_integ_verdict *verdict)
{
    (void)g;
    (void)received;
    (void)plain;
    (void)verdict;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_integ_note_malformed(pqt_integ *g, pqt_integ_verdict *verdict)
{
    (void)g;
    (void)verdict;
    return PQT_E_UNSUPPORTED;
}

void pqt_integ_wipe(pqt_integ *g)
{
    (void)g;
}

const pqt_component_info *pqt_integrity_info(void)
{
    static const pqt_component_info info = {
        "F4", "pqt-integrity", "skeleton: not implemented",
        { (PQT_API_VERSION_MAJOR << 16) | (PQT_API_VERSION_MINOR << 8) | PQT_API_VERSION_PATCH,
          0u, 1428u, 16u, 67108864u, 1u, 60u, 5u, 8u, 64u, 0u }
    };
    return &info;
}
