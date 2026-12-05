/*
 * pqt_integrity.h - Part F4: the per-block integrity layer.
 *
 * Interface: PQT-IF-04, component PQT-AC-07
 * Requirements: PQT-REQ-401 .. PQT-REQ-407
 *
 * F4 sits between the codec and the transfer machine on both endpoints of an
 * authenticated transfer.  Outgoing: F1 emits a plain DATA or ACK, F4 wraps it
 * as ADATA or AACK with a tag.  Incoming: F4 checks the tag of an ADATA or
 * AACK and, only if it is valid, hands F1 the plain DATA or ACK inside.
 *
 * The property the design rests on: for every sequence of datagrams, the
 * events F4 lets through to F1 are events F1 could have received in a base
 * (unauthenticated) transfer, and when no datagram is forged, F1 sees exactly
 * the events of the base transfer.  The authenticated protocol is a
 * conservative extension of the base protocol (PQT-REQ-405).
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_INTEGRITY_H
#define PQT_INTEGRITY_H

#include "pqt_common.h"
#include "pqt_codec.h"
#include "pqt_crypto.h"
#include "pqt_handshake.h"

typedef uint8_t pqt_integ_verdict;
enum {
    PQT_INTEG_PASS    = 1, /* deliver *plain to F1                          */
    PQT_INTEG_DROP    = 2, /* discard silently: no F1 event, no reply, no
                              timer change (PQT-REQ-403)                    */
    PQT_INTEG_ABORT   = 3  /* failures reached auth_failure_max: give F1 a
                              CANCEL event with error_code 2 (PQT-REQ-404)  */
};

typedef struct pqt_integ pqt_integ;  /* opaque */

size_t pqt_integ_state_size(void);

/* Key the layer for one transfer.  keys is copied; the caller wipes its own
 * copy.  ops must outlive the layer. */
pqt_status pqt_integ_init(void *mem, size_t mem_len,
                          const pqt_crypto_ops *ops,
                          const pqt_xfer_keys *keys,
                          uint8_t auth_failure_max,
                          pqt_integ **out);

/* Wrap an outgoing DATA as ADATA, or an outgoing ACK as AACK.  Every other
 * opcode (ERROR, OACK, RRQ, WRQ) is copied to *wrapped unchanged: those
 * packets carry no tag (PQT-REQ-401, PQT-REQ-402).  The tag in *wrapped points
 * into the layer's state, valid until the next call; every other span of
 * *wrapped is a VIEW of the corresponding span of *plain. */
pqt_status pqt_integ_wrap(pqt_integ *g,
                          const pqt_packet *plain,
                          pqt_packet *wrapped);

/* Judge an incoming packet from the bound peer.  On PASS, every span of
 * *plain is a VIEW of the corresponding span of *received, and the driver
 * gives F1 *plain, never *received (07-c-api.md section 8).
 *   ADATA, AACK with a valid tag  -> PASS, *plain is the DATA or ACK inside
 *   ADATA, AACK with a bad tag    -> DROP, or ABORT once failures reach the
 *                                    limit
 *   plain DATA or ACK             -> DROP (counts as a failure): in an
 *                                    authenticated transfer they are forgeries
 *                                    or a downgrade (PQT-REQ-309)
 *   ERROR, OACK                   -> PASS unchanged (06-design.md D-F4-3 says
 *                                    why ERROR is not authenticated)
 *   any other opcode              -> PASS unchanged; F1 ignores a packet its
 *                                    state does not expect (D-F1-2)
 * The tag comparison takes time independent of the tag's contents
 * (PQT-REQ-406). */
pqt_status pqt_integ_unwrap(pqt_integ *g,
                            const pqt_packet *received,
                            pqt_packet *plain,
                            pqt_integ_verdict *verdict);

/* Record a datagram from the bound peer that failed to decode.  In an
 * authenticated transfer it is dropped and counted, never answered. */
pqt_status pqt_integ_note_malformed(pqt_integ *g, pqt_integ_verdict *verdict);

/* Overwrite the transfer keys (PQT-REQ-311).  The driver calls it at the
 * transfer's DONE, whatever the outcome.  Afterward every call but another
 * wipe returns PQT_E_STATE; a second wipe does nothing. */
void pqt_integ_wipe(pqt_integ *g);

const pqt_component_info *pqt_integrity_info(void);

#endif /* PQT_INTEGRITY_H */
