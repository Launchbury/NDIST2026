/*
 * codec.c - Skeleton for part F2: every function declared in
 * pqt_codec.h, each refusing with PQT_E_UNSUPPORTED.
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

pqt_status pqt_decode(pqt_bytes datagram, const pqt_codec_limits *limits, pqt_packet *out, pqt_decode_error *err)
{
    (void)datagram;
    (void)limits;
    (void)out;
    (void)err;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_encode(const pqt_packet *pkt, pqt_buf *out)
{
    (void)pkt;
    (void)out;
    return PQT_E_UNSUPPORTED;
}

pqt_status pqt_option_find(const pqt_packet *pkt, pqt_bytes name, uint16_t *index)
{
    (void)pkt;
    (void)name;
    (void)index;
    return PQT_E_UNSUPPORTED;
}

const pqt_component_info *pqt_codec_info(void)
{
    static const pqt_component_info info = {
        "F2", "pqt-codec", "skeleton: not implemented",
        { (PQT_API_VERSION_MAJOR << 16) | (PQT_API_VERSION_MINOR << 8) | PQT_API_VERSION_PATCH,
          0u, 1428u, 16u, 67108864u, 1u, 60u, 5u, 8u, 64u, 0u }
    };
    return &info;
}
