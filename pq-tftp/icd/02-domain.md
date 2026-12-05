# ICD Layer 2: Domain Model

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

The vocabulary of this ICD.  Each entry gives a term, its meaning in a sentence or two, where the concept comes from, and, where the domain model of the full-scale FTP-TFTP engineering run has the same concept, the entry it distills.  FTP-TFTP is the HOARDE Daemon's NINJA refinement of RFC 959 and RFC 1350; only its prose was drawn on here, never its formal models.

A **Source** of "this design" marks a concept no standard defines, with the design decision that fixes it where there is one.  Keeping the concepts found in the standards apart from the ones made for this demonstrator is what lets a reader check each requirement's Origin in [`03-requirements.md`](03-requirements.md).

One collision of names matters more than the rest.  RFC 1350 uses **mode** for a field of the request that selects how data is represented.  Which endpoint sends the data is a different concept, which this ICD calls **direction** (PQT-DOM-012), and never calls a mode.

## The transfer and its roles

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-001 | transfer | One movement of one file's contents between an initiator and a responder, from the request to exactly one outcome (PQT-DOM-026).  It is carried by one pair of TIDs, and F1 runs one machine for it at each endpoint. | RFC 1350 §§2, 4 | SL-DOM-070 TFTP Transfer; SL-DOM-002 Transfer |
| PQT-DOM-002 | endpoint | One of the two parties to a transfer or a handshake.  In the C API, `pqt_endpoint` is an endpoint's transport address: an IPv4 or IPv6 address and a UDP port. | RFC 1350 §4 | SL-DOM-004 Endpoint |
| PQT-DOM-003 | initiator | The endpoint that sends the request, and, in a PQ build, the KEMINIT before it.  In this demonstrator, the device.  `PQT_ROLE_INITIATOR`. | RFC 1350 §4 | SL-DOM-005 Initiator |
| PQT-DOM-004 | responder | The endpoint that receives a request at port 69, decides it, and answers from a fresh TID.  In this demonstrator, the update server.  `PQT_ROLE_RESPONDER`. | RFC 1350 §4 | SL-DOM-006 Responder |
| PQT-DOM-005 | sender | The endpoint that sends DATA (ADATA in an authenticated transfer) and receives ACKs: the responder on a read, the initiator on a write.  A sender never retransmits on a duplicate ACK (PQT-REQ-206). | RFC 1350 §2; the name is this design's | none; FTP-TFTP's "DATA originator" (SL-DOM-086) |
| PQT-DOM-006 | receiver | The endpoint that receives DATA and sends ACKs: the initiator on a read, the responder on a write.  It dallies after the final block (PQT-DOM-025). | RFC 1350 §2; the name is this design's | none; FTP-TFTP's "ACK originator" (SL-DOM-086) |
| PQT-DOM-007 | transfer identifier (TID) | The UDP port an endpoint uses for one transfer.  The request goes to the responder's port 69; the responder answers from a freshly chosen TID; the initiator binds the first reply from the responder's address as its peer.  A datagram from any other source is answered with ERROR 5 to that source and does not disturb the transfer (PQT-REQ-201, PQT-REQ-202).  A TID keeps transfers from colliding; it is not a security mechanism. | RFC 1350 §§2, 4 | SL-DOM-072 Transfer Identifier |

## Packets and fields

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-008 | request (RRQ, WRQ) | The packet that opens a transfer: opcode 1 (RRQ, a read) or 2 (WRQ, a write), a zero-terminated filename, a zero-terminated mode, and zero or more zero-terminated option name and value pairs, at most 512 octets in all. | RFC 1350 §5; RFC 2347 | SL-DOM-075 Request Packet |
| PQT-DOM-009 | block | The file octets one DATA packet carries.  A full block is exactly the agreed blksize; block *n* begins at the file's octet (*n* − 1) × blksize. | RFC 1350 §§2, 5 | SL-DOM-077 Data Packet |
| PQT-DOM-010 | block number | The 16-bit number of a block, starting at 1 and increasing by one per new block.  An ACK carries the number of the block it acknowledges; ACK 0 answers an option-free WRQ, or acknowledges an OACK to an RRQ.  This design never wraps it: a transfer ends with ERROR 3 rather than need block 65536 (PQT-REQ-211). | RFC 1350 §§4, 5; RFC 2347 | SL-DOM-078 Block Number |
| PQT-DOM-011 | mode | A field of the request that selects the data representation: `netascii`, `octet`, or `mail`, compared without regard to case.  It does not say which way data flows; that is direction (PQT-DOM-012).  Every profile of this design serves `octet` only (PQT-REQ-103). | RFC 1350 §5; RFC 1123 §4.2.2.1 | SL-DOM-076 Transfer Mode |
| PQT-DOM-012 | direction | Read or write: which endpoint sends DATA.  On a **read** (RRQ) the responder sends and the initiator receives; on a **write** (WRQ) the initiator sends and the responder receives.  It is named from the initiator's side, as RFC 1350 names its requests: an RRQ asks the responder to send.  RFC 1350's "mode" is something else, a request field that selects data representation (PQT-DOM-011), so this ICD never calls direction a mode.  A firmware update is a read; a write needs the Write feature.  `pqt_direction`. | RFC 1350 §2 (RRQ, WRQ); the name is this design's | SL-DOM-003 Transfer Direction |
| PQT-DOM-013 | packet, opcode | One TFTP message in one UDP datagram, beginning with a 16-bit opcode: 1 to 5 from RFC 1350; 6 (OACK) from RFC 2347; and, in a PQ build, 0x4B49 (KEMINIT, ASCII `KI`), 0x4B52 (KEMREPLY, `KR`), 0x4144 (ADATA, `AD`), and 0x4141 (AACK, `AA`).  A datagram carries exactly one packet. | RFC 1350 §5; RFC 2347; D-F2-2 | SL-DOM-073 TFTP Packet; SL-DOM-074 Opcode |
| PQT-DOM-014 | ERROR code | The 16-bit code of an ERROR packet.  RFC 1350 defines 0 (not defined), 1 (file not found), 2 (access violation), 3 (disk full or allocation exceeded), 4 (illegal TFTP operation), 5 (unknown transfer ID), 6 (file already exists), and 7 (no such user); RFC 2347 adds 8 (option negotiation refused).  This design also uses 2 for authentication failures and 3 for size ceilings, and D-F1-5 says which code is sent when.  No behavior depends on an ERROR's message text (PQT-REQ-105). | RFC 1350 (Error Codes); RFC 2347 | SL-DOM-081 Error Packet |
| PQT-DOM-015 | malformed datagram | A datagram that does not decode to a packet.  F2 returns one typed failure for it (`pqt_decode_error`).  Whether bytes form a packet is the codec's question; whether a well-formed packet is acceptable now is F1's (PQT-REQ-108). | RFC 1350 §5, which specifies no malformed case; D-F2-3 | SL-DOM-010 Malformed Input |

## Negotiation

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-016 | option | A name and value pair that follows the mode in a request, and that an OACK repeats when it accepts it.  Names compare without regard to case.  This design knows `blksize`, `timeout`, `tsize`, `pqsid`, and `pqnonce` (D-F1-7); a responder omits any other from its OACK. | RFC 2347; RFC 2348; RFC 2349; D-F1-7 | none |
| PQT-DOM-017 | negotiation | One round: the request proposes options, the responder accepts some and omits the rest, and the initiator checks the OACK (D-F1-6).  An omitted option takes its default.  ERROR 8 refuses a whole request or a whole OACK, never one option.  The result is the **agreed parameters**, `pqt_agreed`. | RFC 2347 | SL-DOM-090 Option Negotiation |
| PQT-DOM-018 | OACK | Opcode 6: the options the responder accepted, with their agreed values.  Sent only when at least one option is accepted, in place of DATA 1 (read) or ACK 0 (write) as the first reply.  It carries no tag; the transfer binding protects it instead (PQT-DOM-035). | RFC 2347 | SL-DOM-082 Option Acknowledgment |
| PQT-DOM-019 | blksize, agreed block size | The number of file octets in a full block, not counting the 4-octet header or, in ADATA, the tag.  512 by default.  The `blksize` option requests 8 to 65464, which the responder clamps to PQT-PAR-01.  The agreed value bounds every payload, the decoder's limit, and the final-block test. | RFC 2348 | SL-DOM-091 Blocksize Option |

## Progress and endings

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-020 | lockstep | At most one unacknowledged packet outstanding at a time: the sender sends block *n* + 1 only after ACK *n* (PQT-REQ-210).  Lockstep is what lets one expected block number tell new packets from duplicates, and it is what RFC 7440's window gives up (04-product-line.md, WindowSize). | RFC 1350 §2 | SL-DOM-089 Lockstep Discipline |
| PQT-DOM-021 | final block | The DATA (or ADATA) whose payload is shorter than the agreed blksize, possibly empty.  Decided from the payload length alone, never from the datagram length (PQT-REQ-205, PQT-REQ-407).  A file whose length is a multiple of blksize ends with an empty final block. | RFC 1350 §6; RFC 2348 | SL-DOM-080 Final Data Packet |
| PQT-DOM-022 | retransmission | Resending the last packet when the timer expires, at most PQT-PAR-06 times per packet, after which the endpoint gives up (PQT-REQ-208).  A sender never resends on a duplicate ACK (PQT-REQ-206); a receiver resends its last ACK on a duplicate DATA (PQT-REQ-207). | RFC 1350 §2; RFC 1123 §§4.2.3.1, 4.2.3.2 | SL-DOM-017 Retransmission |
| PQT-DOM-023 | retransmission timeout (RTO) | How long an endpoint waits before retransmitting.  It adapts to measured round trips, by RFC 6298's estimator in integer arithmetic with Karn's rule, and doubles on each timeout up to a configured maximum (D-F1-3). | RFC 1123 §4.2.3.2; RFC 6298 | SL-DOM-087 Retransmission Timer |
| PQT-DOM-024 | timer generation | The number each `SET_TIMER` carries, one greater than the last, starting at 1.  A timer event is acted on only if a timer is armed and the event carries the latest generation, so a stale expiry does nothing (D-F1-2, D-F1-3). | this design | none |
| PQT-DOM-025 | dally | The interval after a receiver acknowledges the final block, during which it resends that ACK whenever the final block arrives again.  When the interval ends, the receiver's transfer is completed. | RFC 1350 §6 | SL-DOM-088 Dallying |
| PQT-DOM-026 | outcome | How a transfer or a handshake ended; each ends exactly once (`pqt_outcome`).  **Completed**: the sender received the final ACK, or the receiver's dally ended; an ERROR or a cancel during the dally also ends it completed, though a failure to store the final block, reported during the dally, ends it aborted.  **Abandoned**: this endpoint gave up because its retransmissions were exhausted; it sends ERROR 0 to a bound peer, but nothing the peer sent ended the transfer.  **Aborted**: every other ending, such as an ERROR from the peer, an ERROR this endpoint sent because it refused or could not continue, or a cancel by the driver (D-F1-1, D-F1-5).  A handshake ends FAILED(abandoned) or FAILED(aborted) on the same terms, and FAILED(aborted) after PQT-PAR-07 bad KEMREPLYs (D-F3-1). | RFC 1350 §§6, 7; PQT-REQ-212; D-F1-1 | SL-DOM-016 Transfer Outcome, which calls an elapsed dally abandoned (see PQT-REQ-212) |

## The PQ layer

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-027 | trust anchor | A public key the device holds from before deployment and that no protocol exchange can change: the update server's ML-KEM-768 encapsulation key, and the firmware vendor's SLH-DSA verification key (`pqt_trust_anchors`, PQT-REQ-301).  Their integrity is assumed; they are not secret. | this design | none |
| PQT-DOM-028 | KEM | Key encapsulation mechanism, nominally ML-KEM-768.  The device encapsulates to the server's public key with fresh randomness and obtains a ciphertext and a shared secret; only the holder of the secret key can decapsulate the ciphertext to the same secret.  Decapsulating an altered ciphertext does not fail: it yields an unrelated secret. | FIPS 203; `pqt_crypto.h` | none |
| PQT-DOM-029 | handshake | KEMINIT, from the device's port to the server's port 69, carrying the device's nonce and a KEM ciphertext; answered by KEMREPLY, carrying a session id and a confirmation tag.  It establishes a session and authenticates the server to the device, and does not authenticate the device (PQT-REQ-312).  It precedes every authenticated request (PQT-REQ-302). | this design (D-F3-1) | none |
| PQT-DOM-030 | transcript hash | `th = H("PQT-v1 transcript" ‖ H(pkS) ‖ N ‖ ct)`: a hash of the server's public key, the device's nonce, and the KEM ciphertext.  The session key and the session id are both functions of it, so a change to any of the three changes both (PQT-REQ-303). | this design (D-F3-2) | none |
| PQT-DOM-031 | session | What a completed handshake leaves both ends holding: a session id and a session key.  The server keeps at most PQT-PAR-08 sessions, each live for a configured lifetime, and when the table is full of live sessions evicts the oldest or, with RefuseWhenFull, refuses the new one (PQT-REQ-307).  One session may carry several transfers, each with its own transfer nonce. | this design (D-F3-4) | none |
| PQT-DOM-032 | session id (sid) | The first 8 octets of the transcript hash.  The server sends it in KEMREPLY, and the device names its session with it in the `pqsid` request option, as 16 lowercase hexadecimal digits.  It is not secret. | this design (D-F3-2, D-F1-7) | none |
| PQT-DOM-033 | key confirmation | The server's proof that it computed the shared secret: `confirm = MAC(Kc, sid)`, under a key derived from the session key.  The device checks it before it treats the session as established.  It is the only thing that authenticates the server (PQT-REQ-304). | this design (D-F3-2) | none |
| PQT-DOM-034 | transfer nonce | 16 fresh octets the device draws for each transfer and sends as the `pqnonce` option, as 32 lowercase hexadecimal digits.  It makes the keys of every transfer in a session different (PQT-SC-308.2). | this design (D-F1-7, D-F3-3) | none |
| PQT-DOM-035 | transfer binding | The octet string `B` of D-F3-3: the request as sent (opcode, filename, mode, and options in canonical order) followed by the agreed parameters, session id and transfer nonce included.  The transfer keys are derived from its hash, so if anyone alters the request or the OACK in flight, the two ends derive different keys and every tag fails (PQT-REQ-308). | this design (D-F3-3) | none |
| PQT-DOM-036 | transfer keys | The data key and the ACK key of one transfer (`pqt_xfer_keys`), derived from the session key and the transfer binding.  The data key tags DATA and the ACK key tags ACK, whichever endpoint sends them.  Wiped when the transfer ends (PQT-REQ-311). | this design (D-F3-3) | none |
| PQT-DOM-037 | tag | A 32-octet MAC, nominally HMAC-SHA-256.  An ADATA's tag covers its block number and payload under the data key; an AACK's covers its block number under the ACK key.  Verified in time that does not depend on where a wrong tag differs (PQT-REQ-406). | this design (D-F4-1) | none |
| PQT-DOM-038 | ADATA, AACK | Opcodes 0x4144 (`AD`) and 0x4141 (`AA`): DATA and ACK with a tag appended.  In an authenticated transfer they are the only form DATA and ACK take, and F4 converts between them and the plain packets F1 sees.  They are not encrypted. | this design (D-F2-2, D-F4-1) | none |
| PQT-DOM-039 | authenticated transfer | A transfer whose agreed parameters accepted `pqsid` and `pqnonce` (`pqt_agreed.pq` is 1).  Its DATA and ACK travel as ADATA and AACK, and F4 drops, before F1 sees them, plain DATA and ACK, packets whose tags fail, and datagrams that fail to decode (PQT-REQ-403). | this design (D-F4-1, D-F4-2) | none |
| PQT-DOM-040 | protected file | A file the server serves only over an authenticated transfer, to a request naming a live session (`pqt_request_facts.resource_protected`, PQT-REQ-310).  Protection says how a file is served, not to whom: any party that completes a handshake may fetch it. | this design (D-F1-4) | none |

## Firmware and the device

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-041 | firmware container | A firmware image as it is stored and transferred: a 68-octet header, the payload, and a 7,856-octet SLH-DSA-SHA2-128s signature by the vendor over the label `"PQT-v1 firmware"` and the header.  The header carries the device class, the version, the security epoch, the payload's length, and the payload's hash. | this design (D-F5-1); FIPS 205 | none |
| PQT-DOM-042 | device class | A 16-octet ASCII field, zero-padded, naming the kind of device an image is for.  An image is accepted only by a device of the same class (PQT-REQ-503). | this design (D-F5-1) | none |
| PQT-DOM-043 | version | A 32-bit number the vendor assigns to an image.  An image is accepted only if its version is greater than the running image's (PQT-REQ-504). | this design (D-F5-1) | none |
| PQT-DOM-044 | security epoch | A 32-bit number the vendor raises only when older images must never run again.  An image is accepted only if its epoch is at least the device's rollback floor (PQT-REQ-505). | this design (D-F5-1) | none |
| PQT-DOM-045 | rollback floor | The lowest security epoch a device accepts or boots, kept in the boot control record.  It rises to the committed image's epoch on commit, and at no other time (PQT-REQ-606). | this design | none |
| PQT-DOM-046 | acceptance verdict | F5's judgment of an image: ACCEPT, or the first reason for refusal in the fixed order of D-F5-2 (INCOMPLETE, TOO_LARGE, MALFORMED, BAD_SIGNATURE, DIGEST_MISMATCH, WRONG_DEVICE, ROLLBACK, NOT_NEWER).  It depends only on the image's octets, the trust anchors, the device's state, and whether the transfer completed (PQT-REQ-507). | this design (D-F5-2) | none |
| PQT-DOM-047 | slot | One of the device's two firmware storage areas, 0 and 1, each holding at most one container. | this design | none |
| PQT-DOM-048 | active slot | The slot holding the committed image, which the device boots when no trial is pending.  The update agent never erases or writes it (PQT-REQ-601). | this design | none |
| PQT-DOM-049 | pending slot | The slot holding an image that F5 accepted and that has not yet run healthily.  There is at most one. | this design | none |
| PQT-DOM-050 | boot control record (BCR) | The 36-octet record of which slot is active, which is pending, how many trials are left, each slot's version, epoch, and validity, and the rollback floor.  It is kept in two copies, each with a sequence number and a CRC-32; the valid copy with the greater sequence number is current, and each write goes to the other copy (PQT-REQ-602). | this design (D-F6-1) | none |
| PQT-DOM-051 | update agent | The half of F6 that runs in the booted firmware.  It writes an incoming image to the inactive slot, has F5 judge it as read back, records it as pending, and commits it after a healthy trial. | this design (D-F6-3) | none |
| PQT-DOM-052 | boot selector | The half of F6 that the bootloader runs.  From the two copies of the record alone it chooses which slot to boot, writing the record first when a trial must be spent (PQT-REQ-607). | this design (D-F6-2) | none |
| PQT-DOM-053 | trial boot | Booting the pending slot while its trial count is positive, after persisting the count less one (PQT-REQ-604).  An image that never reports itself healthy is chosen exactly the configured number of times, and then the device returns to the active slot.  A trial is spent when its decrement is persisted, so a power loss before the image runs spends one; the image runs at most that many times. | this design (D-F6-2) | none |
| PQT-DOM-054 | commit | Making a trial image active once it reports itself healthy: the pending slot becomes active, the rollback floor rises to its epoch, and the other slot is marked invalid if its epoch is below the new floor (PQT-REQ-606). | this design (D-F6-3) | none |
| PQT-DOM-055 | recovery | What the boot selector chooses when no copy of the record is valid, or no valid slot is at or above the floor: it boots nothing (`PQT_SLOT_NONE`) rather than guess (PQT-REQ-607).  What the device does in recovery is outside this ICD. | this design (D-F6-2) | none |

## Composition and judgment

| Id | Term | Meaning | Source | Derived from |
|---|---|---|---|---|
| PQT-DOM-056 | part | One of F1 to F6: a unit that the workshop specifies and implements on its own, with its own header.  F1 is the transfer machine, TID check, request decision, and OACK check; F2 the codec; F3 the handshake; F4 integrity; F5 firmware acceptance; F6 the update agent and boot selector. | this design ([`05-architecture.md`](05-architecture.md)) | none |
| PQT-DOM-057 | component | A unit of the architecture.  Each part is realized by one or more components, and the substrate by the rest ([`05-architecture.md`](05-architecture.md)).  A library implementing a part reports its part, name, implementation, and build parameters through its `pqt_<part>_info` function (`pqt_component_info`). | this design | none |
| PQT-DOM-058 | substrate | What the parts depend on and participants are given: the crypto provider, the drivers, and storage. | this design | none |
| PQT-DOM-059 | driver | The ordinary systems code around the parts.  It owns sockets, the clock, timers, storage, and the random number generator; turns what happens into events; calls the parts; and performs their actions in order.  The device driver and the server driver differ. | this design ([`07-c-api.md`](07-c-api.md)) | none |
| PQT-DOM-060 | crypto provider | The table of operations the PQ parts call (`pqt_crypto_ops`): KEM encapsulation and decapsulation, hash, key derivation, MAC and its verification, signature verification, and wipe.  Treated as ideal functions; nominally ML-KEM-768, SLH-DSA-SHA2-128s, SHA-256, HKDF-SHA-256, and HMAC-SHA-256. | this design; FIPS 203; FIPS 205 | none |
| PQT-DOM-061 | step, event, action | A step is one call into a part: one event in, and an ordered list of actions out, which the driver performs in that order.  Events bring time, datagrams, storage completions, and randomness in; actions take sends, timers, and storage operations out (PQT-REQ-901). | this design ([`06-design.md`](06-design.md)) | SL-DOM-015 Event |
| PQT-DOM-062 | trace | One run of one part: its inputs, step by step, and the outputs each step must produce, with a verdict (`accept` or `reject`) and the criteria (`PQT-SC-nnn.k`) it witnesses.  The corpus judges specifications, models, and implementations alike. | this design ([`../traces/README.md`](../traces/README.md)) | none |
| PQT-DOM-063 | build parameter | A quantity fixed when a build is made (PQT-PAR-01 to PQT-PAR-08), reported in `pqt_build_params`, and changeable by nothing at run time (PQT-REQ-235).  It is the envelope negotiation happens inside, not a negotiated value. | this design ([`04-product-line.md`](04-product-line.md)) | none; FTP-TFTP registers its own as SL-PAR-001 to SL-PAR-004 |
| PQT-DOM-064 | product-line feature | A named capability a build has or lacks, such as BlockSize or PQ.  Each feature the v0.1 C API realizes has a `PQT_FEATURE_*` bit.  A requirement's Feature field names the feature that selects it. | this design ([`04-product-line.md`](04-product-line.md)) | none |
| PQT-DOM-065 | profile | A named build: its features, its parameter bindings, the parts it composes, and the conformance claim it supports, including what it deliberately does not do (PQT-PRF-1 to PQT-PRF-4). | this design ([`04-product-line.md`](04-product-line.md)) | SL-DOM-021 Conformance Profile |

<!--
Local Variables:
auto-fill-function: nil
End:
-->
