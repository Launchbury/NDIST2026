/*
 * pqt_common.h - Shared types for the PQ-TFTP firmware update C API.
 *
 * Part of the NDIST 2026 Digital ICD, layer 6 (language-independent design),
 * concrete binding.  See ../../../07-c-api.md for the ABI rules every
 * implementation follows, whatever language it is written in.
 *
 * Interface: PQT-IF-00 (common types)
 * Requirements: PQT-REQ-901, PQT-REQ-903, PQT-REQ-904, PQT-REQ-906
 *
 * This header states contracts in prose.  It deliberately contains no formal
 * contract language: writing the formal specification of each part is the
 * workshop exercise.
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_COMMON_H
#define PQT_COMMON_H

#include <stddef.h>
#include <stdint.h>

/* ------------------------------------------------------------------------ */
/* Versioning                                                               */
/* ------------------------------------------------------------------------ */

/* Semantic version of this API.  A component built against a different
 * MAJOR version must not be composed with this one. */
#define PQT_API_VERSION_MAJOR 0u
#define PQT_API_VERSION_MINOR 1u
#define PQT_API_VERSION_PATCH 0u

/* ------------------------------------------------------------------------ */
/* Status codes                                                             */
/* ------------------------------------------------------------------------ */

/* Every function in this API that can fail returns a pqt_status; the rest
 * (state sizes, component identity, wipes) cannot fail.  No function reports
 * an error any other way: no errno, no longjmp, no exception or panic
 * crossing the boundary (PQT-REQ-906). */
typedef int32_t pqt_status;

enum {
    PQT_OK                  = 0,  /* the call did what it says                 */
    PQT_E_INVALID_ARGUMENT  = 1,  /* a precondition on an argument was false   */
    PQT_E_CAPACITY          = 2,  /* a caller-supplied buffer or array was too
                                     small; nothing was written               */
    PQT_E_STATE             = 3,  /* the call is not permitted in the current
                                     state of the instance                    */
    PQT_E_UNSUPPORTED       = 4,  /* the feature is not in this build's
                                     product-line configuration               */
    PQT_E_CRYPTO            = 5,  /* a crypto provider operation failed       */
    PQT_E_INTERNAL          = 6   /* an invariant of the implementation broke;
                                     the instance must be discarded           */
};

/* ------------------------------------------------------------------------ */
/* Byte spans                                                               */
/* ------------------------------------------------------------------------ */

/* A read-only, borrowed byte span.  The callee never frees it and never
 * retains the pointer beyond the rules in 07-c-api.md section "Lifetimes":
 *   - spans passed IN to a function are borrowed for that call;
 *   - spans returned OUT point into the instance's own state, valid until
 *     the next call on that same instance, unless the header says the span
 *     is a VIEW of an input, in which case it is valid as long as the
 *     caller keeps that input's storage.
 * Records holding pointers and size_t have one layout per target: parts
 * linked together are built for the same target triple and data model.
 * ptr may be NULL only when len is 0. */
typedef struct pqt_bytes {
    const uint8_t *ptr;
    size_t         len;
} pqt_bytes;

/* A caller-owned output buffer.  The callee writes at most cap bytes and sets
 * len to the number written.  On any non-PQT_OK return, len is 0 and the
 * contents are unspecified. */
typedef struct pqt_buf {
    uint8_t *ptr;
    size_t   cap;
    size_t   len;
} pqt_buf;

/* ------------------------------------------------------------------------ */
/* Endpoints                                                                */
/* ------------------------------------------------------------------------ */

/* A transport endpoint: an address and a UDP port.  The protocol components
 * never interpret the address; they compare endpoints for equality and copy
 * them into actions.  Every action that sends a packet names its destination
 * explicitly as one of these (PQT-REQ-902). */
#define PQT_ADDR_MAX 16u

typedef struct pqt_endpoint {
    uint8_t  addr[PQT_ADDR_MAX]; /* network-order address, zero-padded     */
    uint8_t  addr_len;           /* 4 (IPv4) or 16 (IPv6); 0 means "none"  */
    uint8_t  reserved;           /* must be 0                              */
    uint16_t port;               /* host order                             */
} pqt_endpoint;

/* ------------------------------------------------------------------------ */
/* Flags                                                                    */
/* ------------------------------------------------------------------------ */

/* Booleans cross the boundary as uint8_t holding 0 or 1, never as C bool,
 * so that every language binding sees the same size and the same values. */
typedef uint8_t pqt_flag;

/* ------------------------------------------------------------------------ */
/* Terminal outcomes of a transfer or handshake (PQT-REQ-212)               */
/* ------------------------------------------------------------------------ */

/* ABANDONED is not ABORTED: it means this endpoint's retransmissions were
 * exhausted, so it gave up without knowing whether its peer finished, which
 * RFC 1350 section 6 says can happen to any implementation of the protocol.
 * The ERROR 0 an abandoning endpoint sends to a bound peer does not make the
 * outcome ABORTED.  ABORTED is every other unsuccessful ending: an ERROR
 * received, an ERROR this endpoint sent because it refused or could not
 * continue, or a CANCEL.  A receiver that is dallying ends COMPLETED, unless
 * storing the final block failed (SINK_ERROR), which ends it ABORTED
 * (PQT-DOM-026). */
typedef uint8_t pqt_outcome;
enum {
    PQT_OUTCOME_COMPLETED = 1,
    PQT_OUTCOME_ABORTED   = 2,  /* any other unsuccessful ending            */
    PQT_OUTCOME_ABANDONED = 3   /* this endpoint's retransmissions exhausted */
};

/* ------------------------------------------------------------------------ */
/* Build parameters and component identity                                  */
/* ------------------------------------------------------------------------ */

/* The product-line build parameters every component of one composition must
 * agree on (PQT-REQ-235, 04-product-line.md).  They are constants of a build,
 * reported here so that a composition of components written in different
 * languages can check agreement before it runs. */
typedef struct pqt_build_params {
    uint32_t api_version;        /* (MAJOR << 16) | (MINOR << 8) | PATCH    */
    uint32_t features;           /* bitwise OR of PQT_FEATURE_* below       */
    uint16_t blksize_max;        /* PQT-PAR-01: ceiling on agreed blksize   */
    uint16_t max_options;        /* PQT-PAR-05: option pairs per request    */
    uint32_t tsize_max;          /* PQT-PAR-03: ceiling on transfer size    */
    uint8_t  timeout_min_s;      /* PQT-PAR-02: admissible timeout range    */
    uint8_t  timeout_max_s;
    uint8_t  retransmit_max;     /* PQT-PAR-06: retransmissions per packet  */
    uint8_t  auth_failure_max;   /* PQT-PAR-07: tolerated tag failures      */
    uint16_t session_table_max;  /* PQT-PAR-08: responder session table     */
    uint16_t reserved;           /* must be 0                               */
} pqt_build_params;

/* Feature bits.  Each names a feature of the product-line model. */
enum {
    PQT_FEATURE_BLKSIZE      = 1u << 0,  /* RFC 2348                         */
    PQT_FEATURE_TSIZE        = 1u << 1,  /* RFC 2349 tsize                   */
    PQT_FEATURE_TIMEOUT      = 1u << 2,  /* RFC 2349 timeout                 */
    PQT_FEATURE_PQ           = 1u << 3,  /* PQ handshake + integrity (F3,F4) */
    PQT_FEATURE_PQ_REQUIRED  = 1u << 4,  /* refuse any unauthenticated xfer  */
    PQT_FEATURE_WRITE        = 1u << 5,  /* WRQ (push) direction             */
    PQT_FEATURE_UPDATE_AGENT = 1u << 6,  /* A/B update agent (F6)            */
    PQT_FEATURE_REFUSE_WHEN_FULL = 1u << 7  /* full session table: refuse */
};

/* Identity of one component library.  Every part exports one function
 *     const pqt_component_info *pqt_<part>_info(void);
 * returning a pointer to static, immutable data. */
typedef struct pqt_component_info {
    const char       *part;            /* "F1" .. "F6", or "SUBSTRATE"     */
    const char       *name;            /* e.g. "pqt-codec"                 */
    const char       *implementation;  /* free text: language, tool, team  */
    pqt_build_params  params;
} pqt_component_info;

/* ------------------------------------------------------------------------ */
/* Caller-provided state                                                    */
/* ------------------------------------------------------------------------ */

/* Components never allocate (PQT-REQ-904).  Each stateful component exports
 *     size_t pqt_<part>_state_size(...);
 * and is initialized into caller-provided memory of at least that size,
 * aligned to PQT_STATE_ALIGN.  The handle a component returns is a pointer
 * into that memory; it is valid until the memory is reused. */
#define PQT_STATE_ALIGN 16u

#endif /* PQT_COMMON_H */
