/*
 * transfer.c - Skeleton for part F1: every function declared in
 * pqt_transfer.h, each refusing with PQT_E_UNSUPPORTED.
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

size_t pqt_xfer_state_size(uint16_t blksize_max)
{
    (void)blksize_max;
    return 0;
}

pqt_status pqt_xfer_start_initiator(void *mem, size_t mem_len, const pqt_xfer_config *cfg, const pqt_endpoint *server, const pqt_packet *request, uint32_t now_ms, pqt_xfer **out, pqt_xfer_action *acts, size_t cap, size_t *n_acts)
{
    (void)mem;
    (void)mem_len;
    (void)cfg;
    (void)server;
    (void)request;
    (void)now_ms;
    (void)out;
    (void)acts;
    (void)cap;
    (void)n_acts;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_xfer_start_responder(void *mem, size_t mem_len, const pqt_xfer_config *cfg, const pqt_endpoint *peer, const pqt_agreed *agreed, pqt_flag send_oack, uint32_t now_ms, pqt_xfer **out, pqt_xfer_action *acts, size_t cap, size_t *n_acts)
{
    (void)mem;
    (void)mem_len;
    (void)cfg;
    (void)peer;
    (void)agreed;
    (void)send_oack;
    (void)now_ms;
    (void)out;
    (void)acts;
    (void)cap;
    (void)n_acts;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_xfer_step(pqt_xfer *m, const pqt_xfer_event *ev, pqt_xfer_action *acts, size_t cap, size_t *n_acts)
{
    (void)m;
    (void)ev;
    (void)acts;
    (void)cap;
    (void)n_acts;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_xfer_agreed(const pqt_xfer *m, pqt_agreed *out)
{
    (void)m;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_tid_check(const pqt_xfer *m, const pqt_endpoint *source, pqt_tid_class *cls, pqt_xfer_action *reply)
{
    (void)m;
    (void)source;
    (void)cls;
    (void)reply;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_request_decide(const pqt_packet *request, const pqt_build_params *build, const pqt_request_facts *facts, pqt_request_decision *out)
{
    (void)request;
    (void)build;
    (void)facts;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_oack_check(const pqt_packet *request, const pqt_packet *oack, const pqt_xfer_config *cfg, pqt_oack_verdict *verdict, pqt_agreed *agreed)
{
    (void)request;
    (void)oack;
    (void)cfg;
    (void)verdict;
    (void)agreed;
    return PQT_E_UNSUPPORTED;
}

const pqt_component_info *pqt_transfer_info(void)
{
    static const pqt_component_info info = {
        "F1", "pqt-transfer", "skeleton: not implemented",
        { (PQT_API_VERSION_MAJOR << 16) | (PQT_API_VERSION_MINOR << 8) | PQT_API_VERSION_PATCH,
          0u, 1428u, 16u, 67108864u, 1u, 60u, 5u, 8u, 64u, 0u }
    };
    return &info;
}
