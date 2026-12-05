/*
 * pqt_update.h - Part F6: the device update agent and boot selection.
 *
 * Interface: PQT-IF-06, realized by components PQT-AC-09 (boot selector,
 *            run by the bootloader) and PQT-AC-10 (update agent, run by
 *            the booted firmware)
 * Requirements: PQT-REQ-601 .. PQT-REQ-608
 *
 * The device has two firmware slots, 0 and 1, and a boot control record (BCR)
 * kept in two copies.  An update is written only to the slot that is not
 * active, judged by F5 from what was written, marked pending, and tried; it
 * becomes active only when the new image declares itself healthy.  A power
 * loss at any point, including in the middle of a storage write, leaves the
 * device able to boot an image F5 accepted (PQT-REQ-605).
 *
 * The agent is sans-IO like F1: storage operations are actions, and their
 * completions are events.  It issues one storage operation at a time and
 * waits for its completion, so that the order of persistent effects is the
 * order of actions.
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQT_UPDATE_H
#define PQT_UPDATE_H

#include "pqt_common.h"
#include "pqt_acceptance.h"

/* ------------------------------------------------------------------------ */
/* The boot control record (PQT-REQ-602)                                    */
/*                                                                          */
/* Stored as 36 octets, big-endian, in two copies at fixed locations:       */
/*    0  4  seq            write counter; the valid copy with the higher    */
/*                         seq is the current record                        */
/*    4  1  active_slot    0 or 1                                           */
/*    5  1  pending_slot   0, 1, or 0xFF (none)                             */
/*    6  1  trials_left    trial boots remaining for the pending slot       */
/*    7  1  reserved       zero                                             */
/*    8  4  slot_version[0]                                                 */
/*   12  4  slot_version[1]                                                 */
/*   16  4  slot_epoch[0]                                                   */
/*   20  4  slot_epoch[1]                                                   */
/*   24  1  slot_valid[0]  1 if slot 0 holds an image F5 accepted           */
/*   25  1  slot_valid[1]                                                   */
/*   26  2  reserved       zero                                             */
/*   28  4  rollback_floor                                                  */
/*   32  4  check          CRC-32 (ISO-HDLC) of octets 0..31                */
/* A copy whose check fails, or whose fields are out of range, is invalid.  */
/* The CRC detects torn writes; it is not a defense against an attacker who */
/* can write storage (ASSUMPTIONS.md A-07).                                 */
/* ------------------------------------------------------------------------ */

#define PQT_BCR_LEN      36u
#define PQT_SLOT_NONE    0xFFu
#define PQT_SLOT_COUNT   2u

typedef struct pqt_bcr {
    uint32_t seq;
    uint8_t  active_slot;
    uint8_t  pending_slot;
    uint8_t  trials_left;
    uint8_t  reserved;
    uint32_t slot_version[PQT_SLOT_COUNT];
    uint32_t slot_epoch[PQT_SLOT_COUNT];
    pqt_flag slot_valid[PQT_SLOT_COUNT];
    uint16_t reserved2;
    uint32_t rollback_floor;
} pqt_bcr;

/* Serialize, computing the check field. */
pqt_status pqt_bcr_encode(const pqt_bcr *rec, uint8_t out[PQT_BCR_LEN]);

/* Parse one stored copy.  *valid is 0 if the check fails or a field is out
 * of range; *rec is then zeroed. */
pqt_status pqt_bcr_decode(const uint8_t in[PQT_BCR_LEN],
                          pqt_bcr *rec, pqt_flag *valid);

/* ------------------------------------------------------------------------ */
/* Boot selection (PQT-AC-09)                                                */
/* ------------------------------------------------------------------------ */

typedef struct pqt_boot_decision {
    uint8_t  boot_slot;      /* 0, 1, or PQT_SLOT_NONE: enter recovery      */
    pqt_flag write_first;    /* 1: persist record to copy BEFORE booting    */
    uint8_t  write_copy;     /* 0 or 1, when write_first                    */
    uint8_t  reserved;
    uint8_t  record[PQT_BCR_LEN];  /* when write_first                      */
} pqt_boot_decision;

/* Choose what to boot from the two stored copies (PQT-REQ-604, 607).  A
 * pure function.  When a trial boot is chosen, the decremented trial count
 * is written before control passes to the trial image, so that an image
 * that hangs or resets cannot be tried forever.  A trial is spent when its
 * decrement is written: power lost before the hand-over spends one, so the
 * image runs at most trial_boots times.  seq does not wrap: a
 * pending slot is booted only from a record whose seq is below 2^32 - 2;
 * at 2^32 - 2 it is cleared instead, and at 2^32 - 1 nothing is written
 * and it is ignored, so that START can read the choice back from the
 * record (06-design.md D-F6-2). */
pqt_status pqt_boot_select(const uint8_t copy0[PQT_BCR_LEN],
                           const uint8_t copy1[PQT_BCR_LEN],
                           pqt_boot_decision *out);

/* ------------------------------------------------------------------------ */
/* The update agent (PQT-AC-10)                                              */
/* ------------------------------------------------------------------------ */

typedef struct pqt_update_config {
    uint32_t slot_capacity;  /* octets one slot holds                       */
    uint8_t  trial_boots;    /* trials granted to a newly pending image     */
    uint8_t  reserved[3];    /* must be 0                                   */
} pqt_update_config;

typedef uint8_t pqt_update_event_kind;
enum {
    PQT_UEV_START         = 1, /* after boot: copies and the booted slot    */
    PQT_UEV_HEALTH_OK     = 2, /* the running image declares itself healthy */
    PQT_UEV_INSTALL_BEGIN = 3, /* a transfer of image_len octets begins     */
    PQT_UEV_CHUNK         = 4, /* the next octets, at offset                */
    PQT_UEV_INSTALL_END   = 5, /* the transfer ended with outcome           */
    PQT_UEV_VERDICT       = 6, /* F5's judgment of the slot read back,
                                 * which completes READBACK                */
    PQT_UEV_STORAGE_DONE  = 7, /* the outstanding storage action finished:
                                 * any but READBACK, which VERDICT completes,
                                 * or, if the read failed, STORAGE_DONE
                                 * with storage_ok 0                       */
    PQT_UEV_CANCEL        = 8
};

typedef struct pqt_update_event {
    pqt_update_event_kind kind;
    uint8_t           booted_slot;      /* START                           */
    pqt_flag          storage_ok;       /* STORAGE_DONE                    */
    pqt_outcome       outcome;          /* INSTALL_END                     */
    uint8_t           copy0[PQT_BCR_LEN]; /* START                         */
    uint8_t           copy1[PQT_BCR_LEN]; /* START                         */
    uint32_t          image_len;        /* INSTALL_BEGIN                   */
    uint32_t          offset;           /* CHUNK                           */
    pqt_bytes         data;             /* CHUNK                           */
    pqt_accept_result verdict;          /* VERDICT                         */
} pqt_update_event;

typedef uint8_t pqt_update_action_kind;
enum {
    PQT_UACT_WRITE_BCR  = 1, /* write record to BCR copy write_copy         */
    PQT_UACT_ERASE_SLOT = 2,
    PQT_UACT_WRITE_SLOT = 3, /* write data at offset in slot                */
    PQT_UACT_READBACK   = 4, /* feed slot[0 .. length) to F5, then VERDICT;
                              * STORAGE_DONE, storage_ok 0, if it fails  */
    PQT_UACT_REBOOT     = 5,
    PQT_UACT_REPORT     = 6  /* status, for the operator                    */
};

typedef uint8_t pqt_update_status;
enum {
    PQT_UST_INSTALLED_PENDING = 1, /* written, accepted, rebooting to try   */
    PQT_UST_COMMITTED         = 2, /* the trial image is now active         */
    PQT_UST_REJECTED          = 3, /* F5 refused; see reason                */
    PQT_UST_TRANSFER_FAILED   = 4,
    PQT_UST_STORAGE_FAILED    = 5,
    PQT_UST_TOO_LARGE         = 6,
    PQT_UST_BUSY_IN_TRIAL     = 7  /* no install until the trial commits    */
};

typedef struct pqt_update_action {
    pqt_update_action_kind kind;
    uint8_t            slot;            /* ERASE, WRITE_SLOT, READBACK      */
    uint8_t            write_copy;      /* WRITE_BCR                        */
    pqt_update_status  status;          /* REPORT                           */
    pqt_accept_verdict reason;          /* REPORT, when REJECTED            */
    uint8_t            record[PQT_BCR_LEN]; /* WRITE_BCR                    */
    uint32_t           offset;          /* WRITE_SLOT                       */
    uint32_t           length;          /* READBACK                         */
    pqt_bytes          data;            /* WRITE_SLOT: a VIEW of the CHUNK
                                           event's data                     */
} pqt_update_action;

#define PQT_UPDATE_ACTIONS_MAX 3u

typedef struct pqt_update pqt_update;  /* opaque */

size_t pqt_update_state_size(void);

pqt_status pqt_update_init(void *mem, size_t mem_len,
                           const pqt_update_config *cfg,
                           pqt_update **out);

/* Advance the agent.  START requires a valid record copy, and a booted_slot
 * equal to the slot boot selection chose, given the copies after its write:
 * the pending slot if set, valid, at or above the floor, and seq below
 * 2^32 - 1; else the active slot if valid and at or above the floor.
 * Otherwise PQT_E_INVALID_ARGUMENT (06-design.md D-F6-3).  Requires: no
 * storage action is outstanding, unless ev is the event that completes it:
 * STORAGE_DONE for ERASE_SLOT, WRITE_SLOT, and WRITE_BCR, and VERDICT, in
 * VERIFYING, for READBACK, which the driver completes by having F5 judge
 * the slot read back; a read that fails it completes with STORAGE_DONE and
 * storage_ok 0, which reports STORAGE_FAILED.  Requires: INSTALL_BEGIN only
 * when no install is in progress; while a pending image is on trial it is
 * answered with REPORT BUSY_IN_TRIAL (PQT-REQ-603).  A CHUNK is past the
 * slot's capacity, and reported TOO_LARGE, when offset + data.len exceeds
 * slot_capacity, computed without wrapping: data.len > slot_capacity -
 * offset, since the offset never exceeds the capacity (D-F6-3). */
pqt_status pqt_update_step(pqt_update *u,
                           const pqt_update_event *ev,
                           pqt_update_action *acts, size_t cap,
                           size_t *n_acts);

/* The current record, as the agent believes it is persisted. */
pqt_status pqt_update_record(const pqt_update *u, pqt_bcr *out);

const pqt_component_info *pqt_update_info(void);

#endif /* PQT_UPDATE_H */
