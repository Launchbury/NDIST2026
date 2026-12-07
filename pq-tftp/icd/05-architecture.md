# ICD Layer 5: Architecture

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

The parts the system is made of, the interfaces between them, the two compositions they form, and the properties the architecture is arranged to make provable.  The concrete form of every interface is a C header in [`c-api/include/pqtftp/`](c-api/include/pqtftp/); the rules every implementation of a header follows, in whatever language, are in [`07-c-api.md`](07-c-api.md).

## The shape of it

Every protocol part is **sans-I/O**: a function from (state, input) to (state, outputs) that reads no clock, opens no socket, touches no file, and draws no randomness (PQT-REQ-901).  A **driver**, which is ordinary systems code, owns the sockets, the timers, the storage, and the random number generator.  It turns what happens in the world into events, calls the parts, and performs the actions they return, in order.

This is the arrangement that lets the workshop work.  A part that is a function can be specified as one, modeled as one, and judged by a trace of inputs and outputs, whatever language it is written in.  And because the parts meet only through the driver and through plain-data records, any part can be replaced by another implementation of the same header without the others noticing (PQT-SC-906.2).

## Components

| Id | Component | Part | Header | Kind |
|---|---|---|---|---|
| PQT-AC-01 | Transfer machine | F1 | `pqt_transfer.h` | state machine |
| PQT-AC-02 | TID check | F1 | `pqt_transfer.h` | function |
| PQT-AC-03 | Request decision and OACK check | F1 | `pqt_transfer.h` | functions |
| PQT-AC-04 | Codec | F2 | `pqt_codec.h` | functions |
| PQT-AC-05 | Handshake initiator | F3 | `pqt_handshake.h` | state machine |
| PQT-AC-06 | Handshake responder and session table | F3 | `pqt_handshake.h` | state, with functions over it |
| PQT-AC-07 | Integrity layer | F4 | `pqt_integrity.h` | state machine |
| PQT-AC-08 | Firmware acceptance | F5 | `pqt_acceptance.h` | streaming function |
| PQT-AC-09 | Boot selector | F6 | `pqt_update.h` | function |
| PQT-AC-10 | Update agent | F6 | `pqt_update.h` | state machine |
| PQT-AC-11 | Crypto provider | substrate | `pqt_crypto.h` | function table |
| PQT-AC-12 | Drivers: device driver, server driver | substrate | none (07-c-api.md describes them) | I/O |

The six parts are what participants specify and build.  The substrate is what they are given: the crypto provider is an abstract interface with a nominal instantiation (ML-KEM-768, SLH-DSA-SHA2-128s, SHA-256, HKDF, HMAC), and the drivers are plain code whose only obligation is to perform actions in order.

## Interfaces

| Id | Interface | Between | Carries |
|---|---|---|---|
| PQT-IF-00 | Common types | all | status codes, byte spans, endpoints, outcomes, build parameters, component identity |
| PQT-IF-01 | Transfer | driver and F1 | `pqt_xfer_event` in, `pqt_xfer_action` out; the TID check; the request decision; the OACK check |
| PQT-IF-02 | Codec | driver and F2; F1 uses its types | datagrams to `pqt_packet` and back |
| PQT-IF-03 | Handshake | driver and F3 | events in, `pqt_hs_action` out; transfer keys to the driver |
| PQT-IF-04 | Integrity | driver and F4 | packets in and out, with a verdict |
| PQT-IF-05 | Acceptance | driver and F5 | image octets in, a verdict out |
| PQT-IF-06 | Update | driver and F6 | `pqt_update_event` in, `pqt_update_action` out; boot selection |
| PQT-IF-09 | Crypto provider | F3, F4, F5 and the provider | the operations of `pqt_crypto_ops` |

No part calls another part.  F1 does not call F4, F4 does not call F3, and F6 does not call F5: each hands the driver a record, and the driver passes it on.  The only calls that cross from one component to another are calls into the crypto provider, through its function table.  This is deliberate.  It keeps every part's specification closed over its own header, and it puts every composition decision in one place, the driver, where a reader can see it.

## The device composition

```
                  +-------------------------------------------------------------+
   UDP socket <-> |                        device driver                        | <-> slot storage
   clock, RNG     |                                                             |     boot record
                  |   F2 codec    F1 initiator    F3 initiator    F4 integrity   |
                  |                                F5 acceptance   F6 agent      |
                  +-------------------------------------------------------------+
                                  |              |              |
                                  +------- crypto provider -----+
   at boot:  F6 boot selector reads the two boot record copies and picks a slot
```

One update, as the driver runs it:

1. **Handshake.**  Draw `N` and `E` from the RNG; start F3; send its KEMINIT to the server's port 69; feed it replies and timer expiries until ESTABLISHED or FAILED.
2. **Request.**  Draw a transfer nonce; build the RRQ with `blksize`, `tsize 0`, `pqsid`, and `pqnonce`; start F1 as initiator with `pq_required` 1.
3. **Negotiation.**  When F1 emits NEGOTIATED, derive transfer keys from F3, key F4, and tell F6 `INSTALL_BEGIN` with the agreed `tsize`; complete F6's invalidate and erase before performing F1's next action, which is the ACK 0 that starts data flowing.  If F6 does not reach RECEIVING (it reports TOO_LARGE, BUSY_IN_TRIAL, or STORAGE_FAILED), perform none of F1's remaining actions; give F1 `SINK_ERROR(3)` instead, so the server gets ERROR 3 and no ACK 0 is ever sent.
4. **Transfer.**  For each datagram: decode (F2); TID check (F1); unwrap (F4); step F1 with the packet F4 returned, never the one it was given.  For each DELIVER: give F6 a CHUNK and complete its WRITE_SLOT before sending the ACK that follows, so that nothing is acknowledged before it is stored.  On F4's ABORT, give F1 `CANCEL(2)`.  On a failed storage write, give F1 `SINK_ERROR(3)`.
5. **Verification.**  On DONE, give F6 `INSTALL_END`; on its READBACK, read the slot back and feed it to F5; give F6 the VERDICT, or `STORAGE_DONE` with `storage_ok` 0 if the read fails.  Wipe F4 at DONE, and F3 once no further transfer will use the session (07-c-api.md §8).
6. **Commit.**  F6 writes the pending record and asks to reboot.  The boot selector boots the trial image, which, once it is running properly, gives its own F6 `HEALTH_OK`.

## The server composition

```
                  +-------------------------------------------------------------+
   UDP socket <-> |                        server driver                        | <-> file store
   port 69 and    |                                                             |
   one per TID    |   F2 codec    F1 request decision    F1 responders (many)    |
   clock, RNG     |   F3 responder + session table       F4 (one per transfer)   |
                  +-------------------------------------------------------------+
```

1. **At port 69.**  Discard broadcast datagrams (PQT-REQ-213).  Decode.  A KEMINIT goes to the F3 responder, whose KEMREPLY is sent back from port 69, unless the responder refuses it at a full table (RefuseWhenFull), when nothing is sent.  A request is looked up (does the file exist, is it inside the root, is it protected, is its `pqsid` live) and decided by F1.  A refusal is sent as an ERROR to the request's source.  A request identical to one whose transfer is still live is discarded (PQT-REQ-216).
2. **Per transfer.**  On PROCEED: open a socket on a fresh port (the new TID); if the transfer is authenticated, derive its keys from F3 and key a fresh F4; start an F1 responder; then serve it as the device driver serves its machine, with REQUEST_DATA answered from the file store.
3. **Many at once.**  Each transfer has its own machine, socket, F4, and timer.  They share only the read-only file store and the F3 session table.

## Properties the architecture makes provable

| Id | Property | How the architecture provides it | Requirements |
|---|---|---|---|
| PQT-AP-01 | Each part's behavior is a function of its inputs | sans-I/O parts; time and randomness are inputs | PQT-REQ-901, 903 |
| PQT-AP-02 | Every send has a destination the part chose | every SEND action names `dest` | PQT-REQ-902, 202 |
| PQT-AP-03 | Nothing unauthenticated reaches the transfer machine in an authenticated transfer | F4 sits between the TID check and F1, and the driver routes every datagram from the peer through it | PQT-REQ-403 |
| PQT-AP-04 | The authenticated protocol is the base protocol plus a filter | F1 is the same machine in both; F4 only removes events | PQT-REQ-405 |
| PQT-AP-05 | A part can be replaced without touching the others | parts meet only through the driver and plain-data records | PQT-REQ-906 |
| PQT-AP-06 | Memory is bounded by the build | every state size is a function of build parameters; no part allocates | PQT-REQ-904 |
| PQT-AP-07 | Nothing is booted that F5 did not accept, as read back from storage | F6 marks a slot valid only after a VERDICT on read-back octets | PQT-REQ-603, 605 |
| PQT-AP-08 | The device's acceptance does not depend on the server's honesty | F5 checks the vendor's signature, which the server cannot forge | PQT-REQ-502 |

PQT-AP-04 is the one most worth a participant's attention.  It says that a proof about F1 (that it never resends on a duplicate ACK, say) carries over to the authenticated protocol unchanged, because F4 can only drop events, never invent or reorder them.  That is a claim about composition, and the workshop's multi-language compositions are where it can be tested.

## What the architecture does not decide

- **The driver's scheduling.**  A driver may be single-threaded and event-driven, or use one thread per transfer.  Parts are not reentrant on one instance; distinct instances share nothing.
- **Which language each part is in.**  That is the point.
- **The crypto provider's implementation.**  The provider must meet `pqt_crypto.h`'s contracts, including constant-time tag comparison (PQT-REQ-406); which library supplies them is a build choice.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
