/*
 * pqt_acceptance.h - Part F5: the firmware acceptance policy.
 *
 * Interface: PQT-IF-05, component PQT-AC-08
 * Requirements: PQT-REQ-501 .. PQT-REQ-508
 *
 * F5 decides whether a received image may be installed.  It reads the image
 * as a byte stream, in any chunking, so that an image larger than RAM can be
 * judged; the device driver feeds it the bytes read back from the slot the
 * image was written to, so that what F5 judges is what the device would boot
 * (06-design.md D-F5-3).  The decision depends on nothing but the image, the
 * trust anchors, and the device state passed in.
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_ACCEPTANCE_H
#define PQT_ACCEPTANCE_H

#include "pqt_common.h"
#include "pqt_crypto.h"

/* ------------------------------------------------------------------------ */
/* The firmware container (PQT-REQ-501)                                     */
/*                                                                          */
/*   offset  size  field                                                    */
/*      0      4   magic "PQFW"                                             */
/*      4      1   format version (1)                                       */
/*      5      1   signature suite (PQT_SUITE_V1)                           */
/*      6      2   reserved, zero                                           */
/*      8     16   device class, ASCII, zero-padded                         */
/*     24      4   version, big-endian                                      */
/*     28      4   security epoch, big-endian                               */
/*     32      4   payload length, big-endian                               */
/*     36     32   payload digest, H(payload)                               */
/*     68      n   payload, n = payload length                              */
/*   68+n   7856   signature over the label "PQT-v1 firmware" followed by   */
/*                 the 68 header octets                                     */
/* ------------------------------------------------------------------------ */

#define PQT_FW_MAGIC0          0x50u  /* 'P' */
#define PQT_FW_MAGIC1          0x51u  /* 'Q' */
#define PQT_FW_MAGIC2          0x46u  /* 'F' */
#define PQT_FW_MAGIC3          0x57u  /* 'W' */
#define PQT_FW_FORMAT_V1       1u
#define PQT_FW_HEADER_LEN      68u
#define PQT_FW_CLASS_LEN       16u
#define PQT_FW_SIG_LABEL       "PQT-v1 firmware"

typedef struct pqt_fw_header {
    uint8_t  format;
    uint8_t  sig_suite;
    uint8_t  device_class[PQT_FW_CLASS_LEN];
    uint32_t version;
    uint32_t security_epoch;
    uint32_t payload_len;
    uint8_t  payload_digest[PQT_HASH_LEN];
} pqt_fw_header;

/* What the device knows about itself, from its boot control record. */
typedef struct pqt_device_state {
    uint8_t  device_class[PQT_FW_CLASS_LEN];
    uint32_t active_version;   /* version of the image now running        */
    uint32_t rollback_floor;   /* lowest security epoch it may install    */
    uint32_t image_max;        /* largest container it will judge, octets */
} pqt_device_state;

/* The verdict, and the first reason for refusal in the order 06-design.md
 * D-F5-2 fixes (PQT-REQ-507). */
typedef int32_t pqt_accept_verdict;
enum {
    PQT_ACCEPT              = 0,
    PQT_REJ_INCOMPLETE      = 1,  /* the transfer did not complete          */
    PQT_REJ_TOO_LARGE       = 2,  /* more octets than image_max             */
    PQT_REJ_MALFORMED       = 3,  /* bad magic, format, suite, reserved, or
                                     total length != 68 + n + 7856          */
    PQT_REJ_BAD_SIGNATURE   = 4,
    PQT_REJ_DIGEST_MISMATCH = 5,
    PQT_REJ_WRONG_DEVICE    = 6,
    PQT_REJ_ROLLBACK        = 7,  /* security epoch below the floor         */
    PQT_REJ_NOT_NEWER       = 8   /* version not above the running one      */
};

typedef struct pqt_accept_result {
    pqt_accept_verdict verdict;
    pqt_flag           header_valid; /* verdict is DIGEST_MISMATCH or later */
    uint8_t            reserved[3];
    pqt_fw_header      header;       /* meaningful when header_valid is 1  */
} pqt_accept_result;

typedef struct pqt_accept pqt_accept;  /* opaque */

size_t pqt_accept_state_size(void);

/* Begin judging one image.  ops, anchors, and device must outlive the
 * judgment. */
pqt_status pqt_accept_begin(void *mem, size_t mem_len,
                            const pqt_crypto_ops *ops,
                            const pqt_trust_anchors *anchors,
                            const pqt_device_state *device,
                            pqt_accept **out);

/* Feed the next octets of the image.  Chunks may be any length, including
 * zero; the judgment is the same however the image is split. */
pqt_status pqt_accept_absorb(pqt_accept *a, pqt_bytes chunk);

/* Finish.  transfer_completed is 1 only if F1 reported COMPLETED for the
 * transfer that delivered the image (PQT-REQ-508).  The container's expected
 * length, 68 + payload_len + 7856, can exceed 2^32 - 1: it is computed, with
 * every offset derived from payload_len, in arithmetic that cannot wrap
 * (06-design.md D-F5-2, PQT-SC-501.2). */
pqt_status pqt_accept_finish(pqt_accept *a,
                             pqt_flag transfer_completed,
                             pqt_accept_result *out);

const pqt_component_info *pqt_acceptance_info(void);

#endif /* PQT_ACCEPTANCE_H */
