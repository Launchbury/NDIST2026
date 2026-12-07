/*
 * update.c - Skeleton for part F6: every function declared in
 * pqt_update.h, each refusing with PQT_E_UNSUPPORTED.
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

pqt_status pqt_bcr_encode(const pqt_bcr *rec, uint8_t out[PQT_BCR_LEN])
{
    (void)rec;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_bcr_decode(const uint8_t in[PQT_BCR_LEN], pqt_bcr *rec, pqt_flag *valid)
{
    (void)in;
    (void)rec;
    (void)valid;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_boot_select(const uint8_t copy0[PQT_BCR_LEN], const uint8_t copy1[PQT_BCR_LEN], pqt_boot_decision *out)
{
    (void)copy0;
    (void)copy1;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

size_t pqt_update_state_size(void)
{
    return 0;
}

pqt_status pqt_update_init(void *mem, size_t mem_len, const pqt_update_config *cfg, pqt_update **out)
{
    (void)mem;
    (void)mem_len;
    (void)cfg;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_update_step(pqt_update *u, const pqt_update_event *ev, pqt_update_action *acts, size_t cap, size_t *n_acts)
{
    (void)u;
    (void)ev;
    (void)acts;
    (void)cap;
    (void)n_acts;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_update_record(const pqt_update *u, pqt_bcr *out)
{
    (void)u;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

const pqt_component_info *pqt_update_info(void)
{
    static const pqt_component_info info = {
        "F6", "pqt-update", "skeleton: not implemented",
        { (PQT_API_VERSION_MAJOR << 16) | (PQT_API_VERSION_MINOR << 8) | PQT_API_VERSION_PATCH,
          0u, 1428u, 16u, 67108864u, 1u, 60u, 5u, 8u, 64u, 0u }
    };
    return &info;
}
