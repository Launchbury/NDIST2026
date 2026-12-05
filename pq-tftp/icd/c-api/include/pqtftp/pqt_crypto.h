/*
 * pqt_crypto.h - The abstract cryptographic provider.
 *
 * Interface: PQT-IF-09 (crypto provider, substrate component PQT-AC-11)
 * Requirements: PQT-REQ-301, PQT-REQ-303, PQT-REQ-406, PQT-REQ-502,
 *               PQT-REQ-903
 *
 * The workshop treats every primitive here as an ideal function, the way
 * Tamarin and ProVerif do: a KEM whose shared secret is known only to the two
 * parties, a MAC no one forges without the key, a signature no one forges
 * without the signing key, a hash and a KDF that behave as random oracles.
 * Specifying ML-KEM or SLH-DSA themselves is out of scope (ASSUMPTIONS.md A-01).
 *
 * The provider is a table of function pointers so that a composition can
 * plug in any implementation: a reference library, a hardware module, or a
 * symbolic stand-in that a trace judge uses.  Every operation is a pure
 * function of its arguments and of the keys the provider was configured with:
 * no operation reads a clock, and randomness enters only through the
 * explicit entropy argument of kem_encaps (PQT-REQ-903).
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_CRYPTO_H
#define PQT_CRYPTO_H

#include "pqt_common.h"

/* ------------------------------------------------------------------------ */
/* Sizes.  The nominal instantiation is ML-KEM-768 (FIPS 203), SLH-DSA-     */
/* SHA2-128s (FIPS 205), SHA-256, HKDF-SHA-256, and HMAC-SHA-256.  The      */
/* sizes are fixed by the suite; the behavior is abstract.                  */
/* ------------------------------------------------------------------------ */

#define PQT_SUITE_V1          1u     /* the only suite in version 0.1      */

#define PQT_KEM_PK_LEN        1184u  /* ML-KEM-768 encapsulation key        */
#define PQT_KEM_CT_LEN        1088u  /* ML-KEM-768 ciphertext               */
#define PQT_KEM_SS_LEN        32u    /* shared secret                       */
#define PQT_KEM_ENTROPY_LEN   32u    /* encapsulation randomness            */
#define PQT_SIG_VK_LEN        32u    /* SLH-DSA-SHA2-128s public key        */
#define PQT_SIG_LEN           7856u  /* SLH-DSA-SHA2-128s signature         */
#define PQT_HASH_LEN          32u
#define PQT_KEY_LEN           32u
#define PQT_TAG_LEN           32u
#define PQT_HS_NONCE_LEN      32u    /* device handshake nonce              */
#define PQT_SID_LEN           8u     /* session identifier                  */
#define PQT_XFER_NONCE_LEN    16u    /* per-transfer nonce                  */

/* Opaque state for an incremental hash.  Large enough for SHA-256 and SHA3. */
typedef struct pqt_hash_state {
    uint64_t opaque[32];
} pqt_hash_state;

/* A message given as a list of parts, hashed or MACed as if concatenated.
 * The list form spares every caller a concatenation buffer. */
typedef struct pqt_parts {
    const pqt_bytes *part;
    size_t           count;
} pqt_parts;

typedef struct pqt_crypto_ops {
    void *ctx;  /* passed unchanged as the first argument of every operation */

    /* KEM encapsulation to public key pk, using exactly the given entropy.
     * Deterministic: the same (pk, entropy) gives the same (ct, ss). */
    pqt_status (*kem_encaps)(void *ctx,
                             const uint8_t pk[PQT_KEM_PK_LEN],
                             const uint8_t entropy[PQT_KEM_ENTROPY_LEN],
                             uint8_t ct_out[PQT_KEM_CT_LEN],
                             uint8_t ss_out[PQT_KEM_SS_LEN]);

    /* KEM decapsulation under the secret key this provider was configured
     * with.  ML-KEM decapsulation does not fail on a malformed ciphertext: it
     * returns an unrelated secret (implicit rejection), so a bad ciphertext
     * is detected later, by key confirmation (PQT-REQ-304). */
    pqt_status (*kem_decaps)(void *ctx,
                             const uint8_t ct[PQT_KEM_CT_LEN],
                             uint8_t ss_out[PQT_KEM_SS_LEN]);

    /* Hash of the concatenation of parts. */
    pqt_status (*hash)(void *ctx, pqt_parts msg, uint8_t out[PQT_HASH_LEN]);

    /* Incremental hash, for firmware payloads that do not fit in memory. */
    pqt_status (*hash_init)(void *ctx, pqt_hash_state *st);
    pqt_status (*hash_update)(void *ctx, pqt_hash_state *st, pqt_bytes chunk);
    pqt_status (*hash_final)(void *ctx, pqt_hash_state *st,
                             uint8_t out[PQT_HASH_LEN]);

    /* Key derivation: out = KDF(key, label, context).  label is ASCII. */
    pqt_status (*kdf)(void *ctx,
                      const uint8_t key[PQT_KEY_LEN],
                      pqt_bytes label,
                      pqt_parts context,
                      uint8_t out[PQT_KEY_LEN]);

    /* MAC over the concatenation of parts. */
    pqt_status (*mac)(void *ctx,
                      const uint8_t key[PQT_KEY_LEN],
                      pqt_parts msg,
                      uint8_t tag_out[PQT_TAG_LEN]);

    /* MAC verification.  Sets *valid to 1 or 0.  The time it takes must not
     * depend on where tag and the correct tag first differ (PQT-REQ-406). */
    pqt_status (*mac_verify)(void *ctx,
                             const uint8_t key[PQT_KEY_LEN],
                             pqt_parts msg,
                             const uint8_t tag[PQT_TAG_LEN],
                             pqt_flag *valid);

    /* Signature verification under verification key vk.  Sets *valid. */
    pqt_status (*sig_verify)(void *ctx,
                             const uint8_t vk[PQT_SIG_VK_LEN],
                             pqt_parts msg,
                             const uint8_t sig[PQT_SIG_LEN],
                             pqt_flag *valid);

    /* Overwrite len bytes at p with zeros in a way the compiler may not
     * remove (PQT-REQ-311). */
    void (*wipe)(void *ctx, void *p, size_t len);
} pqt_crypto_ops;

/* The keys a device is provisioned with before it ever runs (PQT-REQ-301).
 * They are public values; their integrity, not their secrecy, is assumed
 * (ASSUMPTIONS.md A-03). */
typedef struct pqt_trust_anchors {
    uint8_t server_kem_pk[PQT_KEM_PK_LEN];  /* update server's KEM key      */
    uint8_t vendor_sig_vk[PQT_SIG_VK_LEN];  /* firmware vendor's signing key */
} pqt_trust_anchors;

#endif /* PQT_CRYPTO_H */
