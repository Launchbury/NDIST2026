/*
 * pqt_handshake.h - Part F3: the post-quantum session handshake, and the
 * binding of a session key to one transfer.
 *
 * Interface: PQT-IF-03, realized by components PQT-AC-05 (initiator, the
 *            device) and PQT-AC-06 (responder and session table, the
 *            update server)
 * Requirements: PQT-REQ-301 .. PQT-REQ-312
 *
 * The handshake runs before any TFTP request, on the server's port 69:
 *
 *   device                                   server
 *     KEMINIT(version, suite, nonce, ct)  ->
 *                                         <- KEMREPLY(version, suite, sid, confirm)
 *
 * The device encapsulates to the server's provisioned public key, so only the
 * holder of the matching secret key can compute the session key; the confirm
 * tag proves the server did.  The server learns nothing about who the device
 * is: authentication is one-way, by design, and 01-conops.md says so
 * (PQT-REQ-312).  The key schedule is fixed in 06-design.md section D-F3-2.
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_HANDSHAKE_H
#define PQT_HANDSHAKE_H

#include "pqt_common.h"
#include "pqt_codec.h"
#include "pqt_crypto.h"
#include "pqt_transfer.h"

/* Keys for one transfer, derived from the session key and the transfer's
 * binding (PQT-REQ-308).  Handed to F4.  Secret: wipe after use. */
typedef struct pqt_xfer_keys {
    uint8_t data_key[PQT_KEY_LEN];  /* tags DATA, whoever sends it          */
    uint8_t ack_key[PQT_KEY_LEN];   /* tags ACK, whoever sends it           */
} pqt_xfer_keys;

typedef struct pqt_hs_config {
    uint8_t  retransmit_max;     /* KEMINIT retransmissions (PQT-PAR-06)    */
    uint8_t  auth_failure_max;   /* bad KEMREPLYs tolerated (PQT-PAR-07)    */
    uint16_t reserved;           /* must be 0                               */
    uint32_t rto_initial_ms;
    uint32_t rto_max_ms;
} pqt_hs_config;

/* ------------------------------------------------------------------------ */
/* Initiator (PQT-AC-05)                                                     */
/* ------------------------------------------------------------------------ */

typedef uint8_t pqt_hs_action_kind;
enum {
    PQT_HACT_NONE         = 0, /* nothing to send: a refused KEMINIT       */
    PQT_HACT_SEND         = 1, /* send packet to dest                      */
    PQT_HACT_SET_TIMER    = 2,
    PQT_HACT_CANCEL_TIMER = 3,
    PQT_HACT_ESTABLISHED  = 4, /* session_id is live; build the request    */
    PQT_HACT_FAILED       = 5  /* no session; outcome says why             */
};

typedef struct pqt_hs_action {
    pqt_hs_action_kind kind;
    pqt_outcome   outcome;      /* FAILED: ABANDONED (no valid reply) or
                                   ABORTED (ERROR received, or too many
                                   invalid replies)                         */
    uint16_t      error_code;   /* FAILED, when an ERROR was involved       */
    pqt_endpoint  dest;         /* SEND                                     */
    pqt_packet    packet;       /* SEND; spans valid until the next call    */
    uint32_t      timer_ms;     /* SET_TIMER                                */
    uint32_t      timer_generation;
    uint8_t       session_id[PQT_SID_LEN]; /* ESTABLISHED                   */
} pqt_hs_action;

#define PQT_HS_ACTIONS_MAX 3u

typedef struct pqt_hs pqt_hs;  /* opaque */

size_t pqt_hs_state_size(void);

/* Start the handshake.  kem_entropy and nonce are fresh randomness supplied
 * by the driver (PQT-REQ-903).  Emits SEND(KEMINIT to server) and SET_TIMER.
 * The machine keeps ops and anchors by pointer: both must outlive it.
 * Requires 1 <= rto_initial_ms <= rto_max_ms, else PQT_E_INVALID_ARGUMENT. */
pqt_status pqt_hs_start(void *mem, size_t mem_len,
                        const pqt_hs_config *cfg,
                        const pqt_crypto_ops *ops,
                        const pqt_trust_anchors *anchors,
                        const pqt_endpoint *server,
                        const uint8_t kem_entropy[PQT_KEM_ENTROPY_LEN],
                        const uint8_t nonce[PQT_HS_NONCE_LEN],
                        uint32_t now_ms,
                        pqt_hs **out,
                        pqt_hs_action *acts, size_t cap, size_t *n_acts);

/* Advance the initiator.  ev uses the transfer event record: PACKET (a
 * KEMREPLY or ERROR from the server's endpoint, its address and port 69),
 * MALFORMED, TIMER, CANCEL.  After ESTABLISHED or FAILED every call returns
 * PQT_E_STATE.
 * A KEMREPLY whose session id or confirm tag is wrong is discarded without
 * any other effect, and counts toward auth_failure_max (PQT-REQ-304). */
pqt_status pqt_hs_step(pqt_hs *hs,
                       const pqt_xfer_event *ev,
                       pqt_hs_action *acts, size_t cap, size_t *n_acts);

/* After ESTABLISHED: derive the keys for one transfer.  request is the RRQ or
 * WRQ exactly as sent; agreed is what F1's OACK check returned.  Both sides
 * compute the same keys only if both saw the same request and the same
 * accepted options (PQT-REQ-308).  Before ESTABLISHED: PQT_E_STATE. */
pqt_status pqt_hs_transfer_keys(const pqt_hs *hs,
                                const pqt_packet *request,
                                const pqt_agreed *agreed,
                                pqt_xfer_keys *out);

/* Overwrite every secret the initiator holds (PQT-REQ-311).  Afterward
 * every call but another wipe returns PQT_E_STATE; a second wipe does
 * nothing. */
void pqt_hs_wipe(pqt_hs *hs);

/* ------------------------------------------------------------------------ */
/* Responder (PQT-AC-06)                                                     */
/* ------------------------------------------------------------------------ */

typedef struct pqt_hs_resp_config {
    uint16_t table_max;          /* PQT-PAR-08: live sessions held         */
    uint8_t  refuse_when_full;   /* RefuseWhenFull: 1 refuses a new session
                                    at a full table, 0 evicts the oldest   */
    uint8_t  reserved;           /* must be 0                              */
    uint32_t session_lifetime_ms;/* a session older than this is dead      */
} pqt_hs_resp_config;

typedef struct pqt_hs_resp pqt_hs_resp;  /* opaque */

/* Defined for 1 <= table_max; 0 is no table, and returns 0. */
size_t pqt_hs_resp_state_size(uint16_t table_max);

/* ops must be configured with the server's KEM secret key; server_pk is the
 * matching public key, which the key schedule hashes.  Both must outlive the
 * responder.  Requires 1 <= table_max, since a table with no slot could
 * neither store a session nor evict one; 1 <= session_lifetime_ms < 2^31;
 * and refuse_when_full equal to the PQT_FEATURE_REFUSE_WHEN_FULL bit of
 * pqt_handshake_info()->params.features (PQT-REQ-235).  Otherwise
 * PQT_E_INVALID_ARGUMENT (06-design.md D-F3-4). */
pqt_status pqt_hs_resp_init(void *mem, size_t mem_len,
                            const pqt_hs_resp_config *cfg,
                            const pqt_crypto_ops *ops,
                            const uint8_t server_pk[PQT_KEM_PK_LEN],
                            pqt_hs_resp **out);

/* Answer one KEMINIT from source.  Writes into *reply a SEND action carrying
 * the KEMREPLY, addressed to source.  The session id is a function of the
 * transcript, so a retransmitted KEMINIT gets the identical KEMREPLY and
 * creates no second session (PQT-REQ-305).  When every slot holds a live
 * session, the oldest, by age modulo 2^32, is evicted (PQT-REQ-307); or,
 * with refuse_when_full, the KEMINIT is refused: *reply has kind
 * PQT_HACT_NONE and nothing is stored.  A replaced or evicted entry is
 * wiped first.  Before it returns, on every path, a refusal included, it
 * wipes ss, the confirmation key, and every copy of Ks it did not store
 * (PQT-REQ-311). */
pqt_status pqt_hs_resp_handle(pqt_hs_resp *r,
                              uint32_t now_ms,
                              const pqt_endpoint *source,
                              const pqt_packet *keminit,
                              pqt_hs_action *reply);

/* Is sid a live session at now_ms?  Feeds pqt_request_facts.session_valid. */
pqt_status pqt_hs_resp_lookup(const pqt_hs_resp *r,
                              uint32_t now_ms,
                              const uint8_t sid[PQT_SID_LEN],
                              pqt_flag *live);

/* Derive the keys for one transfer in session sid (see pqt_hs_transfer_keys).
 * request is the RRQ or WRQ as received; agreed is pqt_request_decide's.
 * A sid that is not live at now_ms: PQT_E_INVALID_ARGUMENT. */
pqt_status pqt_hs_resp_transfer_keys(const pqt_hs_resp *r,
                                     uint32_t now_ms,
                                     const uint8_t sid[PQT_SID_LEN],
                                     const pqt_packet *request,
                                     const pqt_agreed *agreed,
                                     pqt_xfer_keys *out);

/* Wipe every session that is dead at now_ms, empty its slot, and set
 * *wiped to how many were wiped.  Changes nothing lookup or slot choice can
 * see.  The server driver calls it at least once per session_lifetime_ms
 * (PQT-REQ-311, 07-c-api.md section 8). */
pqt_status pqt_hs_resp_expire(pqt_hs_resp *r, uint32_t now_ms,
                              uint16_t *wiped);

/* Overwrite every session (PQT-REQ-311), at shutdown.  Afterward every call
 * but another wipe returns PQT_E_STATE; a second wipe does nothing. */
void pqt_hs_resp_wipe(pqt_hs_resp *r);

const pqt_component_info *pqt_handshake_info(void);

#endif /* PQT_HANDSHAKE_H */
