/*
 * pqtftp.h - Umbrella header for the PQ-TFTP firmware update C API.
 *
 * One header per part, so that a part's implementation, in whatever
 * language, depends only on the headers it names:
 *
 *   pqt_common.h      PQT-IF-00  shared types                  (all parts)
 *   pqt_crypto.h      PQT-IF-09  abstract crypto provider       (substrate)
 *   pqt_codec.h       PQT-IF-02  packet and option codec        F2
 *   pqt_transfer.h    PQT-IF-01  transfer machine, TID check,
 *                                request decision, OACK check   F1
 *   pqt_handshake.h   PQT-IF-03  PQ session handshake           F3
 *   pqt_integrity.h   PQT-IF-04  per-block integrity layer      F4
 *   pqt_acceptance.h  PQT-IF-05  firmware acceptance policy     F5
 *   pqt_update.h      PQT-IF-06  update agent, boot selection   F6
 *
 * Copyright (C) 2026 Sigil Logic
 * SPDX-License-Identifier: CC-BY-NC-SA-4.0
 * Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
 * 4.0 International License; see LICENSE in this exercise's top directory.
 */
#ifndef PQTFTP_H
#define PQTFTP_H

#include "pqt_common.h"
#include "pqt_crypto.h"
#include "pqt_codec.h"
#include "pqt_transfer.h"
#include "pqt_handshake.h"
#include "pqt_integrity.h"
#include "pqt_acceptance.h"
#include "pqt_update.h"

#endif /* PQTFTP_H */
