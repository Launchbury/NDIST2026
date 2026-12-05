/*
 * handshake.c - Skeleton for part F3: every function declared in
 * pqt_handshake.h, each refusing with PQT_E_UNSUPPORTED.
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

size_t pqt_hs_state_size(void)
{
    return 0;
}

pqt_status pqt_hs_start(void *mem, size_t mem_len, const pqt_hs_config *cfg, const pqt_crypto_ops *ops, const pqt_trust_anchors *anchors, const pqt_endpoint *server, const uint8_t kem_entropy[PQT_KEM_ENTROPY_LEN], const uint8_t nonce[PQT_HS_NONCE_LEN], uint32_t now_ms, pqt_hs **out, pqt_hs_action *acts, size_t cap, size_t *n_acts)
{
    (void)mem;
    (void)mem_len;
    (void)cfg;
    (void)ops;
    (void)anchors;
    (void)server;
    (void)kem_entropy;
    (void)nonce;
    (void)now_ms;
    (void)out;
    (void)acts;
    (void)cap;
    (void)n_acts;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_hs_step(pqt_hs *hs, const pqt_xfer_event *ev, pqt_hs_action *acts, size_t cap, size_t *n_acts)
{
    (void)hs;
    (void)ev;
    (void)acts;
    (void)cap;
    (void)n_acts;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_hs_transfer_keys(const pqt_hs *hs, const pqt_packet *request, const pqt_agreed *agreed, pqt_xfer_keys *out)
{
    (void)hs;
    (void)request;
    (void)agreed;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

void pqt_hs_wipe(pqt_hs *hs)
{
    (void)hs;
}

size_t pqt_hs_resp_state_size(uint16_t table_max)
{
    (void)table_max;
    return 0;
}

pqt_status pqt_hs_resp_init(void *mem, size_t mem_len, const pqt_hs_resp_config *cfg, const pqt_crypto_ops *ops, const uint8_t server_pk[PQT_KEM_PK_LEN], pqt_hs_resp **out)
{
    (void)mem;
    (void)mem_len;
    (void)cfg;
    (void)ops;
    (void)server_pk;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_hs_resp_handle(pqt_hs_resp *r, uint32_t now_ms, const pqt_endpoint *source, const pqt_packet *keminit, pqt_hs_action *reply)
{
    (void)r;
    (void)now_ms;
    (void)source;
    (void)keminit;
    (void)reply;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_hs_resp_lookup(const pqt_hs_resp *r, uint32_t now_ms, const uint8_t sid[PQT_SID_LEN], pqt_flag *live)
{
    (void)r;
    (void)now_ms;
    (void)sid;
    (void)live;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_hs_resp_transfer_keys(const pqt_hs_resp *r, uint32_t now_ms, const uint8_t sid[PQT_SID_LEN], const pqt_packet *request, const pqt_agreed *agreed, pqt_xfer_keys *out)
{
    (void)r;
    (void)now_ms;
    (void)sid;
    (void)request;
    (void)agreed;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_hs_resp_expire(pqt_hs_resp *r, uint32_t now_ms, uint16_t *wiped)
{
    (void)r;
    (void)now_ms;
    (void)wiped;
    return PQT_E_UNSUPPORTED;
}

void pqt_hs_resp_wipe(pqt_hs_resp *r)
{
    (void)r;
}

const pqt_component_info *pqt_handshake_info(void)
{
    static const pqt_component_info info = {
        "F3", "pqt-handshake", "skeleton: not implemented",
        { (PQT_API_VERSION_MAJOR << 16) | (PQT_API_VERSION_MINOR << 8) | PQT_API_VERSION_PATCH,
          0u, 1428u, 16u, 67108864u, 1u, 60u, 5u, 8u, 64u, 0u }
    };
    return &info;
}
