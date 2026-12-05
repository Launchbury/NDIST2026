/*
 * pqt_transfer.h - Part F1: the transfer state machine, the request
 * decision and option negotiation, and the transfer-identifier check.
 *
 * Interface: PQT-IF-01, realized by components PQT-AC-01 (transfer
 *            machine), PQT-AC-02 (TID check), and PQT-AC-03 (request
 *            decision and OACK check)
 * Requirements: PQT-REQ-201 .. PQT-REQ-215, PQT-REQ-231 .. PQT-REQ-237,
 *               PQT-REQ-309, PQT-REQ-310, PQT-REQ-901, PQT-REQ-902
 *
 * The transfer machine is a pure function from (state, event) to
 * (state, actions).  It reads no clock and touches no socket: the clock is an
 * event and the socket is an action (PQT-REQ-901).  The same machine serves
 * both endpoint roles (initiator, responder) and both directions (read,
 * write), and so both the device and the update server.
 *
 * The machine never sees the PQ layer.  In a PQ build the endpoint driver
 * passes every datagram from the peer through F4 first, and F4 hands the
 * machine plain DATA and ACK packets; outgoing DATA and ACK are wrapped by F4
 * after the machine emits them.  That is what makes the authenticated
 * protocol a conservative extension of the base one (PQT-REQ-405).
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_TRANSFER_H
#define PQT_TRANSFER_H

#include "pqt_common.h"
#include "pqt_codec.h"
#include "pqt_crypto.h"

/* ------------------------------------------------------------------------ */
/* Roles, directions, outcomes                                              */
/* ------------------------------------------------------------------------ */

typedef uint8_t pqt_role;
enum {
    PQT_ROLE_INITIATOR = 1,  /* sends the request: the device            */
    PQT_ROLE_RESPONDER = 2   /* answers it: the update server            */
};

typedef uint8_t pqt_direction;
enum {
    PQT_DIR_READ  = 1,  /* RRQ: the responder sends DATA (firmware pull) */
    PQT_DIR_WRITE = 2   /* WRQ: the initiator sends DATA (push variant)  */
};

/* The terminal outcomes, pqt_outcome, are in pqt_common.h: F3 and F6 use
 * them too. */

/* ------------------------------------------------------------------------ */
/* Agreed transfer parameters                                               */
/* ------------------------------------------------------------------------ */

/* What one transfer runs under, after negotiation.  Plain data: no pointers,
 * so it can be copied between components and languages freely. */
typedef struct pqt_agreed {
    uint16_t blksize;          /* agreed, or PQT_DEFAULT_BLKSIZE            */
    uint8_t  timeout_s;        /* agreed initial timeout, 0 = not agreed    */
    pqt_flag tsize_known;      /* 1 if tsize was agreed                     */
    uint32_t tsize;            /* agreed transfer size in octets            */
    pqt_flag pq;               /* 1 if the PQ options were accepted         */
    uint8_t  accepted;         /* PQT_ACCEPTED_* bits: the options an OACK
                                  names; 0 means no OACK was sent          */
    uint8_t  reserved[2];      /* must be 0                                 */
    uint8_t  session_id[PQT_SID_LEN];       /* pqsid, when pq is 1          */
    uint8_t  xfer_nonce[PQT_XFER_NONCE_LEN];/* pqnonce, when pq is 1        */
} pqt_agreed;

/* Which options were accepted.  The responder's OACK names exactly these,
 * in this order: blksize, timeout, tsize, pqsid, pqnonce (06-design.md
 * D-F1-7).  PQ covers pqsid and pqnonce together. */
enum {
    PQT_ACCEPTED_BLKSIZE = 1u << 0,
    PQT_ACCEPTED_TIMEOUT = 1u << 1,
    PQT_ACCEPTED_TSIZE   = 1u << 2,
    PQT_ACCEPTED_PQ      = 1u << 3
};

/* ------------------------------------------------------------------------ */
/* Configuration                                                            */
/* ------------------------------------------------------------------------ */

typedef struct pqt_xfer_config {
    pqt_role      role;
    pqt_direction direction;
    pqt_flag      pq_required;   /* initiator: refuse any response that does
                                    not accept the PQ options (PQT-REQ-309) */
    uint8_t       retransmit_max;/* PQT-PAR-06                              */
    uint16_t      blksize_max;   /* the build's PQT-PAR-01; sizes the state */
    uint16_t      reserved;      /* must be 0                               */
    uint32_t      tsize_max;     /* PQT-PAR-03                              */
    uint32_t      rto_initial_ms;/* first retransmission timeout            */
    uint32_t      rto_min_ms;    /* clamp for the adaptive estimate         */
    uint32_t      rto_max_ms;
    uint32_t      dally_ms;      /* how long the final ACK stays resendable */
} pqt_xfer_config;

/* ------------------------------------------------------------------------ */
/* Events (inputs) and actions (outputs)                                    */
/* ------------------------------------------------------------------------ */

typedef uint8_t pqt_xfer_event_kind;
enum {
    PQT_XEV_PACKET       = 1, /* a decoded packet from the bound peer (or,
                                 initiator, the first reply: PQT_TID_FIRST) */
    PQT_XEV_MALFORMED    = 2, /* a datagram from the peer failed to decode  */
    PQT_XEV_TIMER        = 3, /* the timer with this generation expired     */
    PQT_XEV_DATA_READY   = 4, /* sender: the bytes of the requested block   */
    PQT_XEV_SOURCE_ERROR = 5, /* sender: the file could not be read         */
    PQT_XEV_SINK_ERROR   = 6, /* receiver: the data could not be stored     */
    PQT_XEV_CANCEL       = 7  /* the driver ends the transfer: sends ERROR
                                 error_code to the peer if one is bound,
                                 and ends ABORTED; while dallying, sends
                                 nothing and ends COMPLETED (06-design.md
                                 D-F1-1).  F4's ABORT
                                 verdict arrives this way, with error_code 2
                                 (PQT-REQ-404)                              */
};

typedef struct pqt_xfer_event {
    pqt_xfer_event_kind kind;
    uint8_t          reserved[3];
    uint32_t         now_ms;      /* monotonic time of the event, for the
                                     adaptive timeout estimate             */
    pqt_endpoint     source;      /* PACKET, MALFORMED                     */
    pqt_packet       packet;      /* PACKET                                */
    pqt_decode_error decode_error;/* MALFORMED                             */
    uint32_t         timer_generation; /* TIMER                            */
    uint16_t         block;       /* DATA_READY                            */
    uint16_t         error_code;  /* SOURCE_ERROR, SINK_ERROR, CANCEL: the
                                     wire code to send to the peer, 0 .. 8 */
    pqt_bytes        data;        /* DATA_READY: 0 .. agreed blksize octets */
} pqt_xfer_event;

typedef uint8_t pqt_xfer_action_kind;
enum {
    PQT_XACT_SEND         = 1, /* send packet to dest                       */
    PQT_XACT_SET_TIMER    = 2, /* (re)arm the single timer; replaces any    */
    PQT_XACT_CANCEL_TIMER = 3,
    PQT_XACT_BIND_PEER    = 4, /* initiator: the peer's TID is now dest     */
    PQT_XACT_NEGOTIATED   = 5, /* initiator: parameters agreed; in a PQ
                                  build, derive transfer keys before acting
                                  on any later SEND in this list            */
    PQT_XACT_REQUEST_DATA = 6, /* sender: supply the bytes of block         */
    PQT_XACT_DELIVER      = 7, /* receiver: append data, the bytes of block */
    PQT_XACT_DONE         = 8  /* terminal: outcome, and the error code if
                                  an ERROR was sent or received             */
};

typedef struct pqt_xfer_action {
    pqt_xfer_action_kind kind;
    pqt_outcome   outcome;          /* DONE                                 */
    uint16_t      error_code;       /* DONE                                 */
    pqt_endpoint  dest;             /* SEND, BIND_PEER                      */
    pqt_packet    packet;           /* SEND; spans point into the machine's
                                       state, valid until the next call     */
    uint32_t      timer_ms;         /* SET_TIMER                            */
    uint32_t      timer_generation; /* SET_TIMER                            */
    uint16_t      block;            /* REQUEST_DATA, DELIVER                */
    uint16_t      reserved;
    pqt_bytes     data;             /* DELIVER: a VIEW of the payload of the
                                       event's packet                       */
    pqt_agreed    agreed;           /* NEGOTIATED                           */
} pqt_xfer_action;

/* The most actions one step can emit.  A caller that passes at least this
 * many slots never sees PQT_E_CAPACITY. */
#define PQT_XFER_ACTIONS_MAX 6u

/* ------------------------------------------------------------------------ */
/* The transfer machine (PQT-AC-01)                                          */
/* ------------------------------------------------------------------------ */

typedef struct pqt_xfer pqt_xfer;  /* opaque */

/* Octets of caller memory one machine needs, for a build whose blksize
 * ceiling is blksize_max.  Depends on nothing else (PQT-REQ-904). */
size_t pqt_xfer_state_size(uint16_t blksize_max);

/* Start a transfer as the initiator: send request to server (port 69).
 * request is an RRQ or WRQ the caller built; the machine copies it so it can
 * retransmit it.  Emits SEND(request) and SET_TIMER.  Both start functions
 * require 1 <= rto_min_ms <= rto_initial_ms <= rto_max_ms in cfg
 * (06-design.md D-F1-3), else PQT_E_INVALID_ARGUMENT.  This one also
 * requires a request in the initiator's domain, and a call that meets the
 * three build conditions, both in D-F1-6.  The domain: role INITIATOR and an
 * opcode matching cfg->direction; encodable by pqt_encode; mode octet; no
 * option but blksize, timeout, tsize, pqsid, pqnonce; canonical decimals in
 * range (blksize 8..cfg->blksize_max, timeout 1..255, tsize 0 on a read
 * and at most cfg->tsize_max on a write); pqsid and pqnonce both or
 * neither, in D-F1-7's forms, and both when cfg->pq_required is 1.  The
 * build conditions, against pqt_transfer_info()->params: the request names
 * at most max_options options (PQT-PAR-05); each option's feature, and
 * Write for a write, is in features; and cfg->pq_required equals the
 * PQT_FEATURE_PQ_REQUIRED bit (PQT-REQ-235).  Otherwise it
 * returns PQT_E_INVALID_ARGUMENT, emits nothing, and *out is not set. */
pqt_status pqt_xfer_start_initiator(void *mem, size_t mem_len,
                                    const pqt_xfer_config *cfg,
                                    const pqt_endpoint *server,
                                    const pqt_packet *request,
                                    uint32_t now_ms,
                                    pqt_xfer **out,
                                    pqt_xfer_action *acts, size_t cap,
                                    size_t *n_acts);

/* Start a transfer as the responder, after pqt_request_decide said PROCEED.
 * peer is the request's source.  Emits SEND(OACK) when send_oack is 1;
 * otherwise REQUEST_DATA(1) for a read, or SEND(ACK 0) for a write. */
pqt_status pqt_xfer_start_responder(void *mem, size_t mem_len,
                                    const pqt_xfer_config *cfg,
                                    const pqt_endpoint *peer,
                                    const pqt_agreed *agreed,
                                    pqt_flag send_oack,
                                    uint32_t now_ms,
                                    pqt_xfer **out,
                                    pqt_xfer_action *acts, size_t cap,
                                    size_t *n_acts);

/* Advance the machine by one event.
 *
 * Requires: m is a started machine that has not emitted DONE; for PACKET and
 *           MALFORMED, pqt_tid_check classified ev->source as PQT_TID_PEER
 *           or PQT_TID_FIRST.  A foreign source is a precondition failure
 *           (PQT_E_INVALID_ARGUMENT), never a transition (PQT-REQ-202).
 * Ensures:  writes 0 .. PQT_XFER_ACTIONS_MAX actions in the order the driver
 *           must perform them.  Exactly one step in a machine's life emits
 *           DONE, and after it every call returns PQT_E_STATE (PQT-REQ-212).
 */
pqt_status pqt_xfer_step(pqt_xfer *m,
                         const pqt_xfer_event *ev,
                         pqt_xfer_action *acts, size_t cap,
                         size_t *n_acts);

/* The machine's agreed parameters (valid once NEGOTIATED was emitted, or
 * from the start for a responder). */
pqt_status pqt_xfer_agreed(const pqt_xfer *m, pqt_agreed *out);

/* ------------------------------------------------------------------------ */
/* The TID check (PQT-AC-02)                                                 */
/* ------------------------------------------------------------------------ */

typedef uint8_t pqt_tid_class;
enum {
    PQT_TID_PEER    = 1, /* from the bound peer: deliver to the machine    */
    PQT_TID_FIRST   = 2, /* initiator, unbound: the first reply from the
                            server's address; deliver, and the machine binds */
    PQT_TID_FOREIGN = 3  /* anyone else: do NOT deliver; send *reply         */
};

/* Classify a datagram's source for machine m.  For PQT_TID_FOREIGN, *reply is
 * a SEND action carrying ERROR 5 addressed to source itself, never to the
 * peer, and the machine's state is untouched (PQT-REQ-202). */
pqt_status pqt_tid_check(const pqt_xfer *m,
                         const pqt_endpoint *source,
                         pqt_tid_class *cls,
                         pqt_xfer_action *reply);

/* ------------------------------------------------------------------------ */
/* Request decision and option negotiation (PQT-AC-03)                       */
/* ------------------------------------------------------------------------ */

/* Facts about the request's file and session that the server's driver looks
 * up before the decision.  Gathered outside F1 so that F1 stays a function. */
typedef struct pqt_request_facts {
    pqt_flag file_exists;       /* inside the served root                    */
    pqt_flag file_permitted;    /* the name resolves inside the served root  */
    pqt_flag resource_protected;/* the server serves this name only over an
                                   authenticated transfer                    */
    pqt_flag session_valid;     /* the request's pqsid names a live session
                                   in F3's responder table                   */
    uint32_t file_size;         /* RRQ: size in octets, when file_exists     */
    uint32_t space_available;   /* WRQ: octets the server can store          */
} pqt_request_facts;

typedef uint8_t pqt_request_verdict;
enum {
    PQT_REQ_PROCEED = 1,  /* start a responder machine with *agreed         */
    PQT_REQ_REFUSE  = 2   /* send ERROR error_code to the source; no state  */
};

typedef struct pqt_request_decision {
    pqt_request_verdict verdict;
    pqt_flag            send_oack;   /* PROCEED: at least one option accepted */
    uint16_t            error_code;  /* REFUSE                               */
    pqt_agreed          agreed;      /* PROCEED                              */
} pqt_request_decision;

/* Decide a decoded RRQ or WRQ (PQT-REQ-231 .. 236, 214, 310).  The checks run
 * in the order 06-design.md section D-F1-4 fixes, so that which ERROR a
 * request receives is determined.  A pure function of its arguments. */
pqt_status pqt_request_decide(const pqt_packet *request,
                              const pqt_build_params *build,
                              const pqt_request_facts *facts,
                              pqt_request_decision *out);

/* Initiator: judge an OACK against the request that was sent (PQT-REQ-237,
 * PQT-REQ-309).  The transfer machine calls this itself when an OACK
 * arrives; it is exported so that F1's negotiation can be specified and
 * checked on its own.  Given a request outside the initiator's domain
 * (06-design.md D-F1-6), the verdict is REJECT, whatever the OACK names.
 * It does not apply D-F1-6's build conditions: a running machine holds no
 * request that fails them, and called on its own the check judges the
 * request and cfg it is given. */
typedef uint8_t pqt_oack_verdict;
enum {
    PQT_OACK_ACCEPT = 1,  /* proceed under *agreed                          */
    PQT_OACK_REJECT = 2   /* send ERROR 8 to the peer; outcome ABORTED       */
};

pqt_status pqt_oack_check(const pqt_packet *request,
                          const pqt_packet *oack,
                          const pqt_xfer_config *cfg,
                          pqt_oack_verdict *verdict,
                          pqt_agreed *agreed);

const pqt_component_info *pqt_transfer_info(void);

#endif /* PQT_TRANSFER_H */
