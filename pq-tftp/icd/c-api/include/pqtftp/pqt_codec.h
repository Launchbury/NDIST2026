/*
 * pqt_codec.h - Part F2: the packet and option codec.
 *
 * Interface: PQT-IF-02, realized by component PQT-AC-04 (codec)
 * Requirements: PQT-REQ-101 .. PQT-REQ-110
 *
 * Decoding turns one UDP datagram into one packet or one typed failure.  It is
 * total (every byte string gets an answer), bounded (no allocation; nothing is
 * read outside the datagram), and syntactic only: it says what the bytes are,
 * never whether they are acceptable now.  Whether a mode is supported, whether
 * a block number is the expected one, whether an option is accepted: those are
 * decisions of F1 (PQT-REQ-108).
 *
 * Decoded packets borrow from the datagram.  Every pqt_bytes inside a decoded
 * pqt_packet points into the datagram passed to pqt_decode, and is valid only
 * as long as that datagram is.
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_CODEC_H
#define PQT_CODEC_H

#include "pqt_common.h"
#include "pqt_crypto.h"

/* ------------------------------------------------------------------------ */
/* Opcodes (PQT-REQ-101)                                                    */
/* ------------------------------------------------------------------------ */

typedef uint16_t pqt_opcode;

enum {
    PQT_OP_RRQ      = 1,       /* RFC 1350 */
    PQT_OP_WRQ      = 2,       /* RFC 1350 */
    PQT_OP_DATA     = 3,       /* RFC 1350 */
    PQT_OP_ACK      = 4,       /* RFC 1350 */
    PQT_OP_ERROR    = 5,       /* RFC 1350 */
    PQT_OP_OACK     = 6,       /* RFC 2347 */
    /* The PQ layer's packets.  These values are this design's, chosen well
     * clear of the assigned range 1..6; they are not IANA-registered.  A
     * build without PQT_FEATURE_PQ decodes them as PQT_DEC_UNKNOWN_OPCODE. */
    PQT_OP_KEMINIT  = 0x4B49,  /* "KI": device -> server: nonce, KEM ct    */
    PQT_OP_KEMREPLY = 0x4B52,  /* "KR": server -> device: sid, confirm tag */
    PQT_OP_ADATA    = 0x4144,  /* "AD": authenticated DATA                 */
    PQT_OP_AACK     = 0x4141   /* "AA": authenticated ACK                  */
};

/* ------------------------------------------------------------------------ */
/* Error codes carried in ERROR packets (PQT-REQ-105)                       */
/* ------------------------------------------------------------------------ */

enum {
    PQT_ERR_NOT_DEFINED      = 0,  /* see message; emitted only when no other
                                      code applies                          */
    PQT_ERR_FILE_NOT_FOUND   = 1,
    PQT_ERR_ACCESS_VIOLATION = 2,  /* also: authentication failure, PQ layer */
    PQT_ERR_DISK_FULL        = 3,  /* also: transfer size ceiling reached    */
    PQT_ERR_ILLEGAL_OP       = 4,  /* malformed or unsupported request       */
    PQT_ERR_UNKNOWN_TID      = 5,
    PQT_ERR_FILE_EXISTS      = 6,
    PQT_ERR_NO_SUCH_USER     = 7,
    PQT_ERR_OPTION_REFUSED   = 8   /* RFC 2347: negotiation refused          */
};

/* ------------------------------------------------------------------------ */
/* Wire constants                                                           */
/* ------------------------------------------------------------------------ */

#define PQT_DEFAULT_BLKSIZE   512u   /* RFC 1350                           */
#define PQT_BLKSIZE_MIN       8u     /* RFC 2348                           */
#define PQT_BLKSIZE_RFC_MAX   65464u /* RFC 2348                           */
#define PQT_REQUEST_MAX_LEN   512u   /* RFC 2347: request packet ceiling   */
#define PQT_OPTIONS_CAP       16u    /* PQT-PAR-05 reference value; bounds
                                        the option array below             */
#define PQT_HS_VERSION        1u     /* KEMINIT / KEMREPLY version byte    */

/* Exact datagram lengths of the fixed-size PQ packets (PQT-REQ-110). */
#define PQT_KEMINIT_LEN  (2u + 1u + 1u + PQT_HS_NONCE_LEN + PQT_KEM_CT_LEN)
#define PQT_KEMREPLY_LEN (2u + 1u + 1u + PQT_SID_LEN + PQT_TAG_LEN)
#define PQT_AACK_LEN     (2u + 2u + PQT_TAG_LEN)

/* ------------------------------------------------------------------------ */
/* Packets                                                                  */
/* ------------------------------------------------------------------------ */

/* One option name/value pair as it appears on the wire, without the
 * terminating zero bytes.  Names compare without regard to ASCII case. */
typedef struct pqt_option {
    pqt_bytes name;
    pqt_bytes value;
} pqt_option;

/* A decoded or to-be-encoded packet.  A flat record rather than a union, so
 * that every language binding sees the same layout.  Only the fields named
 * for the opcode are meaningful; all others are zero. */
typedef struct pqt_packet {
    pqt_opcode opcode;

    /* RRQ, WRQ: filename, mode, options.  OACK: options only. */
    pqt_bytes  filename;           /* non-empty, contains no zero byte     */
    pqt_bytes  mode;               /* as sent; case is preserved           */
    uint16_t   option_count;
    pqt_option options[PQT_OPTIONS_CAP];

    /* DATA, ADATA, ACK, AACK */
    uint16_t   block;              /* the full 16-bit block number         */
    pqt_bytes  payload;            /* DATA, ADATA: 0 .. max_payload octets */

    /* ADATA, AACK: the tag; KEMREPLY: the confirmation tag */
    pqt_bytes  tag;                /* PQT_TAG_LEN octets                   */

    /* ERROR */
    uint16_t   error_code;         /* any 16-bit value decodes; only 0..8
                                      may be emitted (PQT-REQ-105)          */
    pqt_bytes  error_message;      /* without its terminating zero         */

    /* KEMINIT, KEMREPLY */
    uint8_t    hs_version;         /* PQT_HS_VERSION                       */
    uint8_t    hs_suite;           /* PQT_SUITE_V1                         */
    pqt_bytes  hs_nonce;           /* KEMINIT: PQT_HS_NONCE_LEN octets     */
    pqt_bytes  kem_ciphertext;     /* KEMINIT: PQT_KEM_CT_LEN octets       */
    pqt_bytes  session_id;         /* KEMREPLY: PQT_SID_LEN octets         */
} pqt_packet;

/* ------------------------------------------------------------------------ */
/* Decoding                                                                 */
/* ------------------------------------------------------------------------ */

/* Why a datagram failed to decode.  Every value maps to the wire response
 * PQT_ERR_ILLEGAL_OP, sent by F1 to the datagram's source, except where F1's
 * rules say a datagram is dropped silently (PQT-REQ-213, PQT-REQ-403). */
typedef int32_t pqt_decode_error;

enum {
    PQT_DEC_OK                    = 0,
    PQT_DEC_EMPTY                 = 1,  /* zero-length datagram              */
    PQT_DEC_SHORT_HEADER          = 2,  /* fewer octets than the opcode's
                                           fixed header needs                */
    PQT_DEC_UNKNOWN_OPCODE        = 3,  /* not one of the opcodes above, or
                                           a PQ opcode with PQ disabled      */
    PQT_DEC_REQUEST_TOO_LONG      = 4,  /* RRQ/WRQ over PQT_REQUEST_MAX_LEN  */
    PQT_DEC_UNTERMINATED_FILENAME = 5,
    PQT_DEC_EMPTY_FILENAME        = 6,
    PQT_DEC_UNTERMINATED_MODE     = 7,
    PQT_DEC_INCOMPLETE_OPTION     = 8,  /* odd number of option strings, or
                                           an unterminated name or value     */
    PQT_DEC_EMPTY_OPTION_NAME     = 9,
    PQT_DEC_DUPLICATE_OPTION      = 10, /* same name twice, any case         */
    PQT_DEC_TOO_MANY_OPTIONS      = 11, /* more than max_options pairs       */
    PQT_DEC_PAYLOAD_TOO_LONG      = 12, /* DATA/ADATA payload > max_payload  */
    PQT_DEC_BAD_LENGTH            = 13, /* ACK, AACK, KEMINIT, KEMREPLY not
                                           exactly their fixed length, or an
                                           ADATA too short to hold a tag     */
    PQT_DEC_UNTERMINATED_MESSAGE  = 14, /* ERROR message lacks its zero      */
    PQT_DEC_TRAILING_BYTES        = 15, /* bytes after an ERROR's message    */
    PQT_DEC_BAD_HS_VERSION        = 16, /* KEMINIT/KEMREPLY version or suite */
    PQT_DEC_EMPTY_OACK            = 17  /* OACK naming no option             */
};

/* The limits a decode is performed under.  They come from the transfer's
 * state: before negotiation the payload limit is PQT_DEFAULT_BLKSIZE; after
 * it, the agreed blksize. */
typedef struct pqt_codec_limits {
    uint16_t max_payload;   /* PQT_BLKSIZE_MIN .. the build's blksize_max  */
    uint16_t max_options;   /* 1 .. PQT_OPTIONS_CAP                        */
    pqt_flag pq_enabled;    /* 1: decode PQ opcodes; 0: they are unknown   */
    uint8_t  reserved[3];   /* must be 0                                   */
} pqt_codec_limits;

/* Decode one datagram.
 *
 * Requires: out and err are non-NULL; limits is non-NULL and within range.
 * Ensures:  returns PQT_OK; *err is PQT_DEC_OK and *out holds the packet, or
 *           *err names the first failure in the order the bytes are read
 *           and *out is zeroed.  No byte outside datagram is read, and no
 *           memory is allocated (PQT-REQ-106).
 * Decoding is a function: the same bytes and limits give the same result.
 */
pqt_status pqt_decode(pqt_bytes datagram,
                      const pqt_codec_limits *limits,
                      pqt_packet *out,
                      pqt_decode_error *err);

/* Encode one packet into out.
 *
 * Requires: pkt is well formed for its opcode: no zero byte inside filename,
 *           mode, option names or values, or error_message; tag and PQ fields
 *           have exactly their fixed lengths; error_code is 0..8.
 * Ensures:  on PQT_OK, decoding out->ptr[0 .. out->len) under limits that
 *           admit it yields a packet equal to pkt, field for field
 *           (PQT-REQ-107).  On PQT_E_INVALID_ARGUMENT or PQT_E_CAPACITY,
 *           out->len is 0.
 */
pqt_status pqt_encode(const pqt_packet *pkt, pqt_buf *out);

/* Find an option by name, comparing without regard to ASCII case.  Sets
 * *index to the option's position, or to pkt->option_count if absent. */
pqt_status pqt_option_find(const pqt_packet *pkt,
                           pqt_bytes name,
                           uint16_t *index);

const pqt_component_info *pqt_codec_info(void);

#endif /* PQT_CODEC_H */
