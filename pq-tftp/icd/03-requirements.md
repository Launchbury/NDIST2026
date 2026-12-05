# ICD Layer 3: Requirements

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

Every obligation the six parts carry, each with an identifier, a level, an origin, the source text it is derived from, and the criteria a specification or an implementation is judged by.  Criteria named `PQT-SC-nnn.k` are what the trace corpus exercises: each trace lists the criteria it witnesses (see [`../traces/README.md`](../traces/README.md)).

## How to read an entry

| Field | Meaning |
|---|---|
| **Level** | MUST, MUST NOT, SHOULD, or MAY, in the sense of RFC 2119 |
| **Origin** | **STANDARD**: the source text requires it.  **STANDARD+**: the source requires a weaker form and this design strengthens it.  **PROJECT**: a design decision where the standards are silent; the decision is the requirement, and someone may reasonably disagree with it.  **PQ**: an obligation of the post-quantum layer, which no RFC covers |
| **Part** | F1 to F6, or SYS for the whole composition |
| **Feature** | the product-line feature that selects it ([`04-product-line.md`](04-product-line.md)); **Core** means every build |
| **Source** | the RFC section, or the design decision it records |
| **Derived from** | the requirement in the full-scale FTP-TFTP engineering run that this one distills, where there is one.  FTP-TFTP is the HOARDE Daemon's complete NINJA refinement of RFC 959 and RFC 1350; only its requirements, domain, architecture, and design prose were used here, never its formal models |

Requirements are stated for the role that bears them.  **Sender** means the endpoint sending DATA: the server on a read, the client on a write.  **Receiver** means the endpoint sending ACK.  Requirements that do not name a role bind both.

---

## Codec (F2)

### PQT-REQ-101 · The opcode set is fixed by the build

**Level.** MUST · **Origin.** STANDARD · **Part.** F2 · **Feature.** Core; PQ for the PQ opcodes
**Requirement.** The decoder shall accept opcodes 1 (RRQ), 2 (WRQ), 3 (DATA), 4 (ACK), 5 (ERROR), and 6 (OACK).  In a build with the PQ feature it shall also accept KEMINIT, KEMREPLY, ADATA, and AACK.  Every other opcode shall decode as `PQT_DEC_UNKNOWN_OPCODE`, which is answered as [`06-design.md`](06-design.md) D-F1-5 says: with ERROR 4 at port 69 and from the bound peer of a base transfer, with ERROR 5 from a foreign TID, and not at all in the other cases that table names.
**Source.** RFC 1350 §5 (opcodes 1 to 5); RFC 2347 (opcode 6).  The PQ opcodes are this design's ([`06-design.md`](06-design.md) D-F2-2).
**Derived from.** SL-REQ-200.
**Criteria.**
- **PQT-SC-101.1**: an OACK decodes as an OACK, never as an unknown opcode.
- **PQT-SC-101.2**: opcodes 0 and 7 decode as unknown opcodes.
- **PQT-SC-101.3**: in a build without the PQ feature, opcode 0x4144 (ADATA) decodes as an unknown opcode.
**Note.** RFC 1350 lists five opcodes, and an implementation that reads only RFC 1350 rejects every OACK.  RFC 2347 changes the base wire grammar even for a peer that negotiates nothing.

### PQT-REQ-102 · Request packets parse as zero-terminated strings, with every malformed shape defined

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F2 · **Feature.** Core
**Requirement.** An RRQ or WRQ shall parse as an opcode, a zero-terminated filename, a zero-terminated mode, and zero or more zero-terminated option name and value pairs.  Each of these shapes shall decode to its own typed failure: an empty datagram; an unterminated filename; an empty filename; an unterminated mode; an odd number of option strings or an unterminated name or value; an empty option name; a duplicate option name; more option pairs than the build allows; a request longer than 512 octets.
**Source.** RFC 1350 §5; RFC 2347 (packet format and the 512-octet request ceiling).  RFC 1350 specifies the response to none of these cases; the enumeration is this design's.
**Derived from.** SL-REQ-201, SL-REQ-235.
**Criteria.**
- **PQT-SC-102.1**: each enumerated shape decodes to its own `pqt_decode_error` value.
- **PQT-SC-102.2**: no shape causes a read outside the datagram.
- **PQT-SC-102.3**: a request with an odd number of option strings is a failure, never a request with no options.
**Note.** The request is a sequence of unlength-prefixed strings with no field count, arriving from an unauthenticated source.  Degrading a malformed option list to "no options" is the dangerous reading: it would let a request for `blksize 1428` be served at 512, or let a truncated `pqsid` disappear, turning an authenticated request into an unauthenticated one.

### PQT-REQ-103 · Modes compare without regard to case; this profile serves octet only

**Level.** MUST · **Origin.** STANDARD, restricted by PROJECT · **Part.** F1 (the decision), F2 (the field) · **Feature.** Core
**Requirement.** The mode field shall be compared without regard to case.  `octet` shall be served.  `netascii`, `mail`, and every other value shall be refused with ERROR 4 in the firmware profiles of this design.
**Source.** RFC 1350 §5; RFC 1123 §4.2.2.1 (mail is SHOULD NOT).  RFC 1123 §4.2.4 makes `netascii` a MUST; refusing it is a deliberate restriction of this design, recorded in the conformance claim of each profile.
**Derived from.** SL-REQ-202.
**Criteria.**
- **PQT-SC-103.1**: `octet`, `OCTET`, and `Octet` are one mode.
- **PQT-SC-103.2**: `mail` is refused with ERROR 4 and no transfer starts.
- **PQT-SC-103.3**: `netascii` is refused with ERROR 4 in every profile that does not select the Netascii feature.
**Note.** In RFC 1350, **mode** is a field of the request that selects data representation.  It is not the transfer direction, which this ICD calls **direction** ([`02-domain.md`](02-domain.md) PQT-DOM-012).  A firmware image is binary, so a byte-exact representation is the only one that makes sense here; the restriction is honest only if every profile states it.

### PQT-REQ-104 · DATA carries a 16-bit block number and at most the agreed block size

**Level.** MUST · **Origin.** STANDARD · **Part.** F2, F1 · **Feature.** Core
**Requirement.** A DATA packet shall carry a 16-bit block number, beginning at 1 and increasing by one per new block, followed by between 0 and the agreed block size octets of data.  The decoder shall refuse a DATA payload longer than the limit it decodes under.
**Source.** RFC 1350 §§4, 5; RFC 2348 (`blksize`, default 512).
**Derived from.** SL-REQ-203.
**Criteria.**
- **PQT-SC-104.1**: the block number is 16 bits wide in every representation of the design, formal models included.
- **PQT-SC-104.2**: block 16 follows block 15, and block 256 follows block 255.
- **PQT-SC-104.3**: a DATA payload longer than the agreed block size decodes as `PQT_DEC_PAYLOAD_TOO_LONG`.
- **PQT-SC-104.4**: a receiver does not deliver DATA block 0.
**Note.** A width is not a detail.  It is the domain of every quantifier over the type, so a model that narrows it narrows every property stated over it, and every such property still holds.

### PQT-REQ-105 · ERROR codes are drawn from the defined set, and messages carry no meaning

**Level.** MUST · **Origin.** STANDARD · **Part.** F2, F1 · **Feature.** Core
**Requirement.** Every ERROR an endpoint emits shall carry a code in 0 to 8 with the meaning its defining document gives it.  Code 0 shall be used only where no other code applies.  No behavior shall depend on the text of an ERROR message.
**Source.** RFC 1350 (Error Codes, 0 to 7); RFC 2347 (code 8).
**Derived from.** SL-REQ-207, SL-REQ-005.
**Criteria.**
- **PQT-SC-105.1**: the encoder refuses an ERROR with code 9 or above.
- **PQT-SC-105.2**: the mapping from each internal refusal to its wire code is total and stated in [`06-design.md`](06-design.md) D-F1-5.
- **PQT-SC-105.3**: two ERROR packets differing only in message text cause the same transition.

### PQT-REQ-106 · Decoding is total and bounded

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F2 · **Feature.** Core
**Requirement.** The decoder shall return a packet or a typed failure for every byte string, shall read no octet outside the datagram, and shall allocate no memory.
**Source.** RFC 1350 is silent; the obligation is this design's, stated because the codec is the first thing an unauthenticated packet reaches.
**Derived from.** SL-REQ-001, SL-REQ-002.
**Criteria.**
- **PQT-SC-106.1**: for every datagram of 0 to 1500 octets the decoder returns, and returns `PQT_OK`.
- **PQT-SC-106.2**: decoded spans lie wholly inside the datagram.

### PQT-REQ-107 · Encoding and decoding round-trip

**Level.** MUST · **Origin.** PROJECT · **Part.** F2 · **Feature.** Core
**Requirement.** Decoding the encoding of a well-formed packet shall yield the same packet, field for field.  Encoding the decoding of a datagram that decodes shall yield the same datagram, except that option names keep the case they arrived in.
**Source.** This design's.  [`06-design.md`](06-design.md) D-F2-4 records what decoding preserves and which packets the encoder refuses, which together make the round trip exact.
**Derived from.** SL-REQ-003.
**Criteria.**
- **PQT-SC-107.1**: round-trip holds for every packet in the corpus's codec traces.

### PQT-REQ-108 · Syntax is decided by the codec, acceptability by F1

**Level.** MUST · **Origin.** PROJECT · **Part.** F2, F1 · **Feature.** Core
**Requirement.** The codec shall decide only whether bytes form a packet.  Whether a mode is served, whether a block number is expected, whether an option is accepted, and whether a packet's source may send it shall be decided by F1.
**Source.** This design's.  [`06-design.md`](06-design.md) D-F2-3 lists every check the codec makes, and leaves even an empty mode to F1; D-F1-1, D-F1-4, and D-F1-7 hold the checks F1 makes.
**Derived from.** SL-REQ-004.
**Criteria.**
- **PQT-SC-108.1**: DATA block 0 decodes; F1 does not deliver it.
- **PQT-SC-108.2**: an RRQ with mode `mail` decodes; F1 refuses it.

### PQT-REQ-109 · Option names compare without regard to case, and option count is bounded

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F2 · **Feature.** Core
**Requirement.** Option names shall be compared without regard to ASCII case.  A request naming one option twice, in any case, shall decode as `PQT_DEC_DUPLICATE_OPTION`.  A request with more option pairs than the build parameter PQT-PAR-05 shall decode as `PQT_DEC_TOO_MANY_OPTIONS`.
**Source.** RFC 2347 (names are case-insensitive).  The treatment of duplicates and the count bound are this design's.
**Derived from.** SL-REQ-235.
**Criteria.**
- **PQT-SC-109.1**: `blksize` and `BLKSIZE` in one request is a duplicate.
- **PQT-SC-109.2**: a request with PQT-PAR-05 + 1 option pairs is refused with ERROR 4, never decoded with the excess ignored.
**Note.** Ignoring options past a limit would be fail-open: the option ignored could be `pqsid`.

### PQT-REQ-110 · PQ packets have fixed formats and exact lengths

**Level.** MUST · **Origin.** PQ · **Part.** F2 · **Feature.** PQ
**Requirement.** KEMINIT, KEMREPLY, and AACK shall decode only at exactly their fixed lengths, and ADATA only when it carries a full tag after its payload, with formats as [`06-design.md`](06-design.md) D-F2-2 states.  A KEMINIT or KEMREPLY with an unknown version or suite shall decode as `PQT_DEC_BAD_HS_VERSION`.
**Source.** This design's ([`06-design.md`](06-design.md) D-F2-2 for the formats, D-F2-3 for the order of the checks); no RFC defines the PQ packets.  Refusing every other version or suite closes one path to a downgrade ([`01-conops.md`](01-conops.md) PQT-TS-02).
**Criteria.**
- **PQT-SC-110.1**: a KEMINIT one octet short or one octet long decodes as `PQT_DEC_BAD_LENGTH`.
- **PQT-SC-110.2**: an ADATA's payload length is the datagram length minus 4 minus the tag length, and is checked against the agreed block size.

---

## Transfer (F1)

### PQT-REQ-201 · Transfer identifiers are fresh and bound for the transfer

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F1 (binding), SYS (choice) · **Feature.** Core
**Requirement.** Each endpoint shall use a freshly chosen TID for each transfer.  The responder shall send its first reply from its new TID.  The initiator shall bind the peer's TID from the first reply that comes from the address it sent its request to.  Thereafter each endpoint shall accept packets for the transfer only from the bound peer TID.
**Source.** RFC 1350 §4.  The choice is made by the driver from fresh randomness, which is this design's strengthening.
**Derived from.** SL-REQ-210.
**Criteria.**
- **PQT-SC-201.1**: the initiator's machine emits BIND_PEER with the first reply's source.
- **PQT-SC-201.2**: two consecutive transfers use different responder TIDs.
**Note.** The TID is collision avoidance, as RFC 1350 says.  Over a 16-bit space visible to anyone on path, no choice of generator makes it a security mechanism, and this ICD does not claim it is one.  The PQ layer is what authenticates a transfer.

### PQT-REQ-202 · A packet from an unknown TID is answered to its originator and does not disturb the transfer

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 (TID check) · **Feature.** Core
**Requirement.** A datagram whose source is not the transfer's bound peer shall be answered with ERROR 5 sent to the datagram's source, and shall not be delivered to the transfer machine.  The transfer shall continue as if the datagram had not arrived.
**Source.** RFC 1350 §2 ("an error packet is sent to the originating host"; the only error that does not end a transfer) and §4 ("while not disturbing the transfer").
**Derived from.** SL-REQ-211.
**Criteria.**
- **PQT-SC-202.1**: the ERROR 5's destination is the datagram's source, never the peer.
- **PQT-SC-202.2**: the machine's state is unchanged: the same block is expected, and the timer is neither reset nor canceled.
- **PQT-SC-202.3**: every action that sends a packet names its destination (PQT-REQ-902).
**Note.** Sending that ERROR to the peer instead would turn an unauthenticated packet from anyone who can guess two 16-bit numbers into a way to end someone else's transfer.

### PQT-REQ-203 · Acknowledgments carry the block they acknowledge; a write is acknowledged with block 0

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core; Write for WRQ
**Requirement.** The responder shall answer an option-free WRQ with ACK block 0, and shall acknowledge each DATA with an ACK carrying that DATA's block number.  The initiator of a read shall acknowledge an OACK with ACK block 0.
**Source.** RFC 1350 §§4, 5; RFC 2347 (ACK 0 for an OACK to an RRQ).
**Derived from.** SL-REQ-204.
**Criteria.**
- **PQT-SC-203.1**: an option-free WRQ is answered by ACK 0.
- **PQT-SC-203.2**: the block number an emitted ACK carries and the block number the machine expects next are two values in the design, never one value used for both.

### PQT-REQ-204 · An ERROR is neither acknowledged nor retransmitted, and receiving one ends the transfer

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** An endpoint shall not acknowledge or retransmit an ERROR.  An endpoint receiving an ERROR from its peer shall end the transfer and send nothing.  The outcome shall be **aborted**, unless the endpoint is a receiver dallying after the final block, whose transfer has already completed ([`06-design.md`](06-design.md) D-F1-1).
**Source.** RFC 1350 §§2, 7.
**Derived from.** SL-REQ-205.
**Criteria.**
- **PQT-SC-204.1**: receipt of an ERROR from the peer emits CANCEL_TIMER and DONE(aborted), or DONE(completed) while dallying, and no SEND.
- **PQT-SC-204.2**: the machine has an event for receiving an ERROR, in every role and state.

### PQT-REQ-205 · A transfer ends on a DATA payload shorter than the agreed block size

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** A DATA packet whose payload length is less than the agreed block size shall be the final block.  The predicate shall be computed from the payload length alone, never from datagram length arithmetic, and never from a constant 512 once a block size is agreed.
**Source.** RFC 1350 §§2, 6; RFC 2348 ("the number of data octets; it does not include the four octets of TFTP header").
**Derived from.** SL-REQ-212.
**Criteria.**
- **PQT-SC-205.1**: at block size 512, a 511-octet payload is final and a 512-octet payload is not.
- **PQT-SC-205.2**: at agreed block size 1428, a 1428-octet payload is not final and a 512-octet payload is.
- **PQT-SC-205.3**: a file whose length is a multiple of the block size ends with a zero-length final DATA.
- **PQT-SC-205.4**: in an authenticated transfer the payload length excludes the tag (PQT-REQ-407).
**Note.** RFC 1350 §6's parenthetical "(i.e., Datagram length < 516)" is the target of two verified errata that disagree with each other.  The main clause, "a DATA packet that contains between 0 and 511 bytes of data", is unambiguous, and it is the one this requirement follows.

### PQT-REQ-206 · The sender never retransmits on a duplicate ACK

**Level.** MUST NOT · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** The sender shall never resend the current DATA packet on receipt of a duplicate ACK.  A duplicate ACK shall cause no action at all.
**Source.** RFC 1123 §4.2.3.1, a normative MUST, confirmed in its §4.2.4 summary.
**Derived from.** SL-REQ-213.
**Criteria.**
- **PQT-SC-206.1**: a duplicate ACK produces no SEND, no timer change, and no state change.
- **PQT-SC-206.2**: in the interleaving RFC 1123 §4.2.3.1 works through, each DATA is sent once, apart from retransmissions caused by the timer.
**Note.** This is the fix for the Sorcerer's Apprentice Syndrome, and it is asymmetric on purpose: the receiver may answer a duplicate DATA (PQT-REQ-207), the sender must not answer a duplicate ACK.  A design that handles duplicates symmetrically is tidy, and it is the bug RFC 1123 describes: every packet is then sent twice for the rest of the transfer.

### PQT-REQ-207 · The receiver may re-acknowledge a duplicate DATA without advancing

**Level.** MAY · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** On a duplicate of the last DATA it acknowledged, the receiver may resend that ACK.  It shall not advance the expected block, deliver the data again, or change its timer.  This design does resend.
**Source.** RFC 1123 §4.2.3.1, closing discussion; RFC 1350 §§4, 6.
**Derived from.** SL-REQ-214.
**Criteria.**
- **PQT-SC-207.1**: a duplicate DATA elicits the previous ACK again, and no DELIVER.

### PQT-REQ-208 · Retransmission is adaptive and bounded

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F1 · **Feature.** Core
**Requirement.** An endpoint that times out shall retransmit its last packet.  Successive timeouts for the same packet shall grow at least exponentially, from an initial value adapted to measured round trips as [`06-design.md`](06-design.md) D-F1-3 states.  After PQT-PAR-06 retransmissions of one packet without progress, the endpoint shall send ERROR 0 to its peer, if it has bound one, and end the transfer **abandoned**.
**Source.** RFC 1123 §4.2.3.2 ("MUST use an adaptive timeout"; "at least an exponential backoff").  RFC 1350 bounds nothing; the bound is this design's.
**Derived from.** SL-REQ-215.
**Criteria.**
- **PQT-SC-208.1**: the intervals of successive retransmissions of one packet strictly increase until they reach the configured maximum.
- **PQT-SC-208.2**: after PQT-PAR-06 retransmissions the machine emits DONE(abandoned), never DONE(aborted).
- **PQT-SC-208.3**: the bound is a parameter of the build; nothing in the design fixes it at a particular small number.
**Note.** RFC 1350 permits retransmission forever and RFC 1123 forbids that, and RFC 1123 governs.  Every bound here traces to RFC 1123 or to this design, never to RFC 1350.

### PQT-REQ-209 · The final acknowledgment is dallied

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F1 · **Feature.** Core
**Requirement.** A receiver that has acknowledged the final DATA shall stay able to resend that ACK for the dally interval, shall resend it each time the final DATA arrives again, and shall end the transfer **completed** when the interval ends.
**Source.** RFC 1350 §6, which permits the receiver to end on sending the final ACK and says "dallying is encouraged".  This design strengthens that to a MUST: the dally lets the receiver answer a retransmitted final DATA, so that a sender whose final ACK was lost can still end completed.
**Derived from.** SL-REQ-216.
**Criteria.**
- **PQT-SC-209.1**: a final DATA arriving again during the dally elicits the final ACK again.
- **PQT-SC-209.2**: the dally timer's expiry emits DONE(completed).
- **PQT-SC-209.3**: a storage failure on the final block, reported while dallying, sends ERROR 3 and ends aborted.
**Note.** Dallying makes the sender's uncertainty rarer; it cannot remove it, because the last message of a protocol shaped like this one is unacknowledgeable.

### PQT-REQ-210 · At most one packet is outstanding

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core (not WindowSize)
**Requirement.** In the lockstep protocol an endpoint shall have at most one unacknowledged packet outstanding.
**Source.** RFC 1350 §2.
**Derived from.** SL-REQ-217.
**Criteria.**
- **PQT-SC-210.1**: the sender requests block n+1 only after ACK n.
**Note.** The WindowSize feature (RFC 7440) breaks this invariant, so the windowed protocol is a different state machine, not this one with a parameter changed ([`04-product-line.md`](04-product-line.md)).

### PQT-REQ-211 · Block numbers do not wrap

**Level.** MUST · **Origin.** PROJECT · **Part.** F1 · **Feature.** Core
**Requirement.** A transfer shall use block numbers 1 to 65535 only.  A sender whose block 65535 would be full shall instead send ERROR 3 and end the transfer **aborted**; so shall a receiver that receives a full block 65535.  The largest transferable file is therefore 65535 × blksize − 1 octets, and a responder that knows a file is larger shall refuse the request with ERROR 3.
**Source.** RFC 1350 does not say what happens when the block number is exhausted, and implementations disagree about wrapping to 0 or to 1.  This design refuses to wrap.
**Derived from.** SL-REQ-218.
**Criteria.**
- **PQT-SC-211.1**: no machine emits a DATA or ACK with a block number reached by wrapping.
- **PQT-SC-211.2**: at blksize 1428 the ceiling is 93,583,979 octets, above the reference PQT-PAR-03 of 64 MiB.
**Note.** Refusing to wrap also keeps the PQ layer's tags unique within a transfer (PQT-REQ-401): a wrapped block number would let an old tagged block be replayed as a new one.

### PQT-REQ-212 · Every transfer reaches exactly one of three outcomes

**Level.** MUST · **Origin.** PROJECT · **Part.** F1 · **Feature.** Core
**Requirement.** Every transfer shall end exactly once, with outcome **completed**, **abandoned**, or **aborted**.  **Abandoned** means this endpoint's retransmissions were exhausted (PQT-REQ-208): it gave up, and nothing its peer sent ended the transfer.  **Aborted** means every other unsuccessful ending: an ERROR received from the peer, an ERROR this endpoint sent because it refused or could not continue, or a cancel by the driver.  The ERROR 0 that an abandoning endpoint sends does not make its ending aborted.  A sender whose final ACK never arrives ends **abandoned**.  A receiver whose dally ends ends **completed**, and so does one that receives an ERROR or is canceled while dallying (PQT-DOM-026), unless storing the final block failed, in which case it ends **aborted** (PQT-SC-209.3).
**Source.** RFC 1350 §6: when the sender of the last DATA times out, "the transfer may still have been completed successfully".  Surfacing that uncertainty as its own outcome is this design's.
**Derived from.** SL-REQ-030, SL-REQ-031, SL-REQ-219.
**Criteria.**
- **PQT-SC-212.1**: each machine emits DONE exactly once, and nothing after it.
- **PQT-SC-212.2**: retransmission exhaustion yields abandoned, never aborted.
- **PQT-SC-212.3**: no property of the form "the transfer completes or the initiator learns that it did not" is stated anywhere: it is false for TFTP by design.
**Note.** FTP-TFTP's SL-REQ-219 also calls a transfer whose dally elapses **abandoned**.  This ICD calls it **completed** for the receiver, which holds every block and has acknowledged the last one; the uncertainty belongs to the sender.  Reviewers should decide whether that departure is right.

### PQT-REQ-213 · Broadcast requests are ignored

**Level.** SHOULD · **Origin.** STANDARD · **Part.** SYS (server driver) · **Feature.** Core
**Requirement.** A request received on a broadcast address shall be discarded before decoding, with no ERROR and no state.
**Source.** RFC 1123 §4.2.3.5.
**Derived from.** SL-REQ-224.
**Criteria.**
- **PQT-SC-213.1**: a broadcast request produces no packet and no machine.

### PQT-REQ-214 · Unavailable files are refused without revealing existence outside the root

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F1 (request decision) · **Feature.** Core
**Requirement.** An RRQ for a file that does not exist inside the served root shall be refused with ERROR 1.  A request whose name does not resolve inside the served root shall be refused with ERROR 2, whether or not anything exists at that name.
**Source.** RFC 1350 (Error Codes); RFC 1123 §4.2.3.4.
**Derived from.** SL-REQ-221.
**Criteria.**
- **PQT-SC-214.1**: a missing file inside the root yields ERROR 1.
- **PQT-SC-214.2**: a name outside the root yields ERROR 2.

### PQT-REQ-215 · A sink or source failure ends the transfer with a defined code

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** When the receiver cannot store data, it shall send ERROR 3 to the peer and end **aborted**.  When the sender cannot read data, it shall send the code its driver reports (1, 2, or 0) and end **aborted**.
**Source.** RFC 1350 (Error Codes).
**Derived from.** SL-REQ-223.
**Criteria.**
- **PQT-SC-215.1**: SINK_ERROR(3) emits SEND(ERROR 3) to the peer and DONE(aborted).

### PQT-REQ-216 · A duplicate request starts no second transfer

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS (server driver) · **Feature.** Core
**Requirement.** A request identical to one that already started a live transfer from the same source endpoint shall be discarded.  The live transfer's own retransmission recovers a lost first reply.
**Source.** RFC 1350 is silent.  A server that starts a second transfer for a retransmitted request sends two streams of DATA to one client, from two TIDs, and the client must answer the second with ERROR 5 (PQT-REQ-202).
**Criteria.**
- **PQT-SC-216.1**: a retransmitted RRQ while its transfer is live creates no second machine.

---

## Options (F1)

### PQT-REQ-231 · Negotiation is one round, accept or omit

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** Negotiation shall be one request and at most one OACK.  An option the responder does not accept shall be left out of the OACK, and the transfer shall run on that option's default.  ERROR 8 shall be sent only when a request or an OACK is refused as a whole, and it ends the transfer.
**Source.** RFC 2347.
**Derived from.** SL-REQ-230.
**Criteria.**
- **PQT-SC-231.1**: an unrecognized option is omitted from the OACK and the transfer proceeds.
- **PQT-SC-231.2**: the responder never sends ERROR 8 because it declines one option.

### PQT-REQ-232 · Block size is clamped to the build ceiling

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** BlockSize
**Requirement.** The responder shall accept a `blksize` of 8 to 65464, clamp it down to PQT-PAR-01, and answer with the clamped value.  A value outside 8 to 65464, or one that is not a decimal number, shall be omitted.  The agreed value shall bound every payload, the decode limit, and the termination predicate.
**Source.** RFC 2348 (range 8 to 65464; a responder may answer a smaller value).
**Derived from.** SL-REQ-231.
**Criteria.**
- **PQT-SC-232.1**: requests for 7 and 65465 are omitted from the OACK.
- **PQT-SC-232.2**: a request for 65464 under PQT-PAR-01 = 1428 is answered 1428.
- **PQT-SC-232.3**: the termination predicate uses the agreed value.

### PQT-REQ-233 · Timeout is echoed exactly or omitted

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** TimeoutOption
**Requirement.** The responder shall accept a `timeout` inside PQT-PAR-02 by echoing exactly the requested value, and shall omit it otherwise.  A value written with a leading zero is omitted, since the OACK writes decimals without one ([`06-design.md`](06-design.md) D-F1-7).  An accepted timeout is the initial retransmission interval, and backoff still applies.
**Source.** RFC 2349 (range 1 to 255; the echoed value must match).
**Derived from.** SL-REQ-232.
**Criteria.**
- **PQT-SC-233.1**: the OACK's timeout equals the request's, or is absent.
- **PQT-SC-233.2**: 0 and 256 are omitted.
- **PQT-SC-233.3**: `05` is omitted, although its value is inside PQT-PAR-02.

### PQT-REQ-234 · Transfer size is a limit, and is not trusted

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F1 · **Feature.** Core; TransferSize for the option
**Requirement.** The responder shall answer an RRQ's `tsize` of 0 with the file's size, and shall echo a WRQ's accepted `tsize` exactly, omitting one written with a leading zero.  It shall refuse with ERROR 3, before any data, a WRQ whose `tsize` exceeds available space or PQT-PAR-03.  Every receiver shall enforce PQT-PAR-03 itself, whatever `tsize` the peer stated.
**Source.** RFC 2349.  The independent enforcement is this design's.
**Derived from.** SL-REQ-233.
**Criteria.**
- **PQT-SC-234.1**: an RRQ with `tsize 0` is answered with the file's size.
- **PQT-SC-234.2**: a receiver whose peer stated a small `tsize` and then sent more data stops at PQT-PAR-03 with ERROR 3.
- **PQT-SC-234.3**: a device refuses, with ERROR 8, an OACK whose `tsize` exceeds its slot capacity (PQT-REQ-237).
- **PQT-SC-234.4**: a WRQ whose `tsize` exceeds the space available is refused with ERROR 3, and no transfer starts.
- **PQT-SC-234.5**: a WRQ's `tsize` of `04194304` is omitted, and the WRQ proceeds without it.

### PQT-REQ-235 · Option ceilings are constants of the build

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** PQT-PAR-01 to PQT-PAR-08 shall be fixed when a build is made, reported by every component's `info` function, and changeable by no configuration file, environment variable, argument, or protocol exchange.  A composition shall refuse to start if its components report different values.  The configuration records a driver passes to a part (`pqt_xfer_config`, `pqt_hs_config`, and the rest) are how the build's values reach a part that is compiled once and composed into many builds: a driver shall pass the values its build reports, or, where the design says so, a tighter one: on the device, `tsize_max` is the smaller of PQT-PAR-03 and the slot's capacity ([`06-design.md`](06-design.md) D-F1-6).  Two fields select a feature rather than a ceiling, and a part shall refuse either with `PQT_E_INVALID_ARGUMENT` when it differs from the feature bit its own `info` reports: `pqt_xfer_config.pq_required` at `pqt_xfer_start_initiator` (PQRequired), and `pqt_hs_resp_config.refuse_when_full` at `pqt_hs_resp_init` (RefuseWhenFull).  The agreement check shall also refuse a features word that breaks a constraint of [`04-product-line.md`](04-product-line.md).  A trace's `setup` states the build it runs under, which may be a test build with smaller ceilings than any profile.
**Source.** This design's.  [`07-c-api.md`](07-c-api.md) §7 states the agreement check and its reason: components built with different parameters were built for different products, and composing them would let one accept what another cannot hold.
**Derived from.** SL-REQ-236.
**Criteria.**
- **PQT-SC-235.1**: every component of a composition reports equal values in every field of `pqt_build_params` but `api_version`, and the same MAJOR version in it, and a features word that meets every constraint of [`04-product-line.md`](04-product-line.md).
- **PQT-SC-235.2**: `pqt_xfer_start_initiator` refuses, with `PQT_E_INVALID_ARGUMENT` and no action, a `pq_required` that differs from F1's PQRequired bit, a request naming an option whose feature F1's build lacks, a request naming more options than F1's build's `max_options` (PQT-PAR-05), and a WRITE direction in a build without Write.
- **PQT-SC-235.3**: `pqt_hs_resp_init` refuses, with `PQT_E_INVALID_ARGUMENT`, a `refuse_when_full` that differs from F3's RefuseWhenFull bit.

### PQT-REQ-236 · An OACK carries only accepted options, and only when there are some

**Level.** MUST · **Origin.** STANDARD · **Part.** F1 · **Feature.** Core
**Requirement.** An OACK shall name exactly the options the responder accepted, with their agreed values.  A request with no accepted option shall get no OACK: DATA block 1 for a read, ACK block 0 for a write.
**Source.** RFC 2347.
**Derived from.** SL-REQ-206.
**Criteria.**
- **PQT-SC-236.1**: a request with one recognized and one unrecognized option gets an OACK naming only the recognized one.
- **PQT-SC-236.2**: an option-free RRQ gets DATA 1, never an empty OACK.

### PQT-REQ-237 · The initiator checks the OACK

**Level.** MUST · **Origin.** STANDARD+ · **Part.** F1 · **Feature.** Core
**Requirement.** The initiator shall refuse an OACK with ERROR 8, ending **aborted**, if it names an option the request did not name, raises `blksize` above the requested value or below 8, changes `timeout`, states a `tsize` the device cannot hold, or changes `pqsid` or `pqnonce`.  The initiator shall start no transfer whose request is outside the initiator's domain of [`06-design.md`](06-design.md) D-F1-6, and its OACK check shall reject against such a request, so that every option an OACK may accept is one the device can encode, hold, and have echoed exactly.
**Source.** RFC 2347 (a client that refuses an OACK sends ERROR 8).  The individual checks follow from RFC 2348 and RFC 2349 and from this design's PQ options.
**Criteria.**
- **PQT-SC-237.1**: an OACK naming an unrequested option is refused with ERROR 8.
- **PQT-SC-237.2**: an OACK raising `blksize` above the request is refused with ERROR 8.
- **PQT-SC-237.3**: `pqt_xfer_start_initiator` refuses, with `PQT_E_INVALID_ARGUMENT` and no action, a request naming an option twice in different case, a `windowsize`, a `timeout` of `05` or `0`, a read's `tsize` other than `0`, a `blksize` above `cfg.blksize_max`, a mode other than `octet`, an opcode that does not match `cfg.direction`, an empty filename, a filename holding a zero octet, or a request of more than 512 octets; and it refuses every request when `cfg.role` is RESPONDER.
- **PQT-SC-237.4**: an OACK checked against such a request is rejected, even one that echoes it exactly.

---

## PQ handshake (F3)

### PQT-REQ-301 · The device is provisioned with two trust anchors

**Level.** MUST · **Origin.** PQ · **Part.** F3, F5 · **Feature.** PQ; UpdateAgent for the vendor key
**Requirement.** Before deployment the device shall hold the update server's KEM public key and the firmware vendor's signature verification key, and shall be unable to change either through any protocol exchange.
**Source.** [`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-03.  Anchors that a protocol exchange could change would be anchors an attacker could change ([`01-conops.md`](01-conops.md) PQT-TS-04, PQT-RR-08).
**Criteria.**
- **PQT-SC-301.1**: no event of any part changes `pqt_trust_anchors`.

### PQT-REQ-302 · The handshake precedes every authenticated request

**Level.** MUST · **Origin.** PQ · **Part.** F3 · **Feature.** PQ
**Requirement.** In a PQ build the device shall complete a handshake, as [`06-design.md`](06-design.md) D-F3-1 states, before it sends a request carrying `pqsid`.
**Source.** [`06-design.md`](06-design.md) D-F3-1, in which the request carries the session id that only an established handshake yields.
**Criteria.**
- **PQT-SC-302.1**: the device sends no request carrying `pqsid` before ESTABLISHED.

### PQT-REQ-303 · The session key binds the whole handshake transcript

**Level.** MUST · **Origin.** PQ · **Part.** F3 · **Feature.** PQ
**Requirement.** The session key shall be derived from the KEM shared secret and a hash of the server's public key, the device's nonce, and the KEM ciphertext, by the key schedule of D-F3-2.
**Source.** [`06-design.md`](06-design.md) D-F3-2.  Binding the device's fresh nonce is what makes a recorded KEMREPLY fail against a new handshake ([`01-conops.md`](01-conops.md) PQT-TS-03).
**Criteria.**
- **PQT-SC-303.1**: changing any of public key, nonce, or ciphertext changes the session key and the session id.

### PQT-REQ-304 · The server proves it holds the key, and the device checks before going on

**Level.** MUST · **Origin.** PQ · **Part.** F3 · **Feature.** PQ
**Requirement.** KEMREPLY shall carry the session id and a confirmation tag computed from the session key.  The device shall verify both before ESTABLISHED.  A KEMREPLY that fails verification shall be discarded with no other effect, and after PQT-PAR-07 such failures the handshake shall end FAILED(aborted).
**Source.** [`06-design.md`](06-design.md) D-F3-1 (the device's checks and the failure count) and D-F3-2 (the confirmation tag).  It is what catches a tampered KEM ciphertext or KEMREPLY ([`01-conops.md`](01-conops.md) PQT-TS-01).
**Criteria.**
- **PQT-SC-304.1**: a KEMREPLY with a wrong confirm tag produces no ESTABLISHED and no SEND.
- **PQT-SC-304.2**: a valid KEMREPLY arriving after a forged one still establishes the session.
**Note.** ML-KEM decapsulation of a tampered ciphertext does not fail; it returns an unrelated secret.  Key confirmation is where tampering is caught.

### PQT-REQ-305 · The session id is a function of the transcript, and the responder is idempotent

**Level.** MUST · **Origin.** PQ · **Part.** F3 · **Feature.** PQ
**Requirement.** The session id shall be derived from the transcript hash.  A retransmitted KEMINIT shall receive the identical KEMREPLY and shall not create a second session.
**Source.** [`06-design.md`](06-design.md) D-F3-2 (the session id) and D-F3-4 (the responder's table).  Idempotence is what lets a device recover a lost KEMREPLY by resending KEMINIT ([`01-conops.md`](01-conops.md) PQT-OS-02).
**Criteria.**
- **PQT-SC-305.1**: two identical KEMINITs yield identical KEMREPLYs and one table entry.

### PQT-REQ-306 · The handshake retransmits within a bound

**Level.** MUST · **Origin.** PQ · **Part.** F3 · **Feature.** PQ
**Requirement.** The device shall retransmit an unanswered KEMINIT with the backoff of PQT-REQ-208, and after PQT-PAR-06 retransmissions end FAILED(abandoned).  An ERROR from the server shall end FAILED(aborted).
**Source.** [`06-design.md`](06-design.md) D-F3-1, whose timers follow D-F1-3 without samples.  A lost KEMINIT or KEMREPLY is the case it recovers ([`01-conops.md`](01-conops.md) PQT-OS-02).
**Criteria.**
- **PQT-SC-306.1**: KEMINIT is resent byte-identical.
- **PQT-SC-306.2**: an ERROR from the server's endpoint ends FAILED(aborted) with its code; an ERROR from anywhere else changes nothing.
- **PQT-SC-306.3**: the timeout after PQT-PAR-06 retransmissions ends FAILED(abandoned).

### PQT-REQ-307 · The responder's session table is bounded

**Level.** MUST · **Origin.** PROJECT · **Part.** F3 · **Feature.** PQ; RefuseWhenFull
**Requirement.** The responder shall hold at most PQT-PAR-08 live sessions.  A new session arriving at a table full of live sessions shall evict the oldest, or, in a build with RefuseWhenFull, shall be refused, with nothing stored and nothing sent.  A session older than its configured lifetime shall be dead.
**Source.** [`06-design.md`](06-design.md) D-F3-4.  The bound is this design's answer to a KEMINIT flood ([`01-conops.md`](01-conops.md) PQT-TS-05, PQT-RR-04).  Whether a full table evicts or refuses is the server designer's choice (Joe Kiniry, 2026-12-04), made as the feature RefuseWhenFull ([`04-product-line.md`](04-product-line.md)).
**Criteria.**
- **PQT-SC-307.1**: without RefuseWhenFull, the (PQT-PAR-08 + 1)th session evicts the first, whose id then looks up as dead.
- **PQT-SC-307.2**: a session looks up as live until its lifetime has elapsed since it was created, and as dead from then on; a retransmitted KEMINIT does not extend it.
- **PQT-SC-307.3**: with RefuseWhenFull, a KEMINIT for a new session at a table full of live sessions gets no reply and changes nothing; a retransmitted KEMINIT of a live session is still answered; and once an entry has died, the refused KEMINIT is answered and stored.
**Note.** Eviction lets a flood of KEMINITs push out a legitimate session before its request arrives; refusal lets the same flood lock out every new handshake, while keeping the sessions already made.  Both are denial of service.  Which is better is the server designer's choice, and a fair question for the red team.

### PQT-REQ-308 · Each of the device's transfers gets its own keys, bound to what both sides agreed

**Level.** MUST · **Origin.** PQ · **Part.** F3 · **Feature.** PQ
**Requirement.** The keys of one transfer shall be derived from the session key and a hash of the request (opcode, filename, mode, requested options in canonical order) and of the agreed parameters, including the per-transfer nonce, by D-F3-3.  Separate keys shall tag DATA and ACK.
**Source.** [`06-design.md`](06-design.md) D-F3-3.  It defends against tampering with the untagged RRQ and OACK, and against replaying into one of the device's transfers the blocks of another ([`01-conops.md`](01-conops.md) PQT-TS-01, PQT-TS-03).
**Criteria.**
- **PQT-SC-308.1**: if the filename, any requested option, or any agreed value differs between the two sides, their keys differ, and every authenticated packet fails verification.
- **PQT-SC-308.2**: two transfers in one session with different `pqnonce` values have different keys.
**Note.** This binding is what makes tampering with the RRQ or the OACK fail closed: neither packet carries a tag, but a change to either leaves the two ends with different keys.  The freshness is the device's alone: it chooses a fresh `pqnonce` for every request it sends.  The server adds none, so a recorded request replayed to it while its session lives derives the keys of the transfer that request began, and the server runs that transfer again ([`01-conops.md`](01-conops.md) PQT-RR-15).  This is accepted as a residual risk, and is a question for the red team (Joe Kiniry, 2026-12-04).

### PQT-REQ-309 · A device that requires authentication refuses every downgrade

**Level.** MUST · **Origin.** PQ · **Part.** F1 (OACK check), F4 · **Feature.** PQRequired
**Requirement.** A device built with PQRequired shall refuse with ERROR 8, ending **aborted**, any response to its request that does not accept `pqsid` and `pqnonce` with their requested values: an OACK without them, or DATA block 1 with no OACK.  It shall start no transfer whose request does not name both, in the forms [`06-design.md`](06-design.md) D-F1-7 gives, and its OACK check shall accept only an OACK that names both with the requested values, whatever the request named.  After keys are derived, a plain DATA or ACK from the peer shall be dropped as a forgery.
**Source.** RFC 2347 lets a responder omit any option.  A man in the middle can therefore strip the PQ options from an OACK, and only the device's own policy can refuse that.
**Criteria.**
- **PQT-SC-309.1**: DATA 1 in reply to a PQ request yields ERROR 8 and DONE(aborted).
- **PQT-SC-309.2**: an OACK omitting `pqsid` yields ERROR 8.
- **PQT-SC-309.3**: with `pq_required` 1, `pqt_xfer_start_initiator` refuses a request naming only `pqsid`, or a malformed `pqsid`, with `PQT_E_INVALID_ARGUMENT`, and sends nothing.
- **PQT-SC-309.4**: with `pq_required` 1, an OACK checked against a request naming only `pqsid` is rejected, even when it echoes that `pqsid` exactly.

### PQT-REQ-310 · The server serves protected files only over authenticated transfers

**Level.** MUST · **Origin.** PQ · **Part.** F1 (request decision) · **Feature.** PQ
**Requirement.** The server shall refuse with ERROR 2 a request for a protected file that lacks a `pqsid` naming a live session, or lacks a well-formed `pqnonce`.  This check shall precede the existence check, so that an unauthenticated requester learns nothing about which protected files exist.
**Source.** [`06-design.md`](06-design.md) D-F1-4: check 4, and the reason it precedes checks 5 and 6.  It is the server's answer to a request stripped of its PQ options ([`01-conops.md`](01-conops.md) PQT-TS-02).
**Criteria.**
- **PQT-SC-310.1**: an RRQ for a protected file without `pqsid` yields ERROR 2.
- **PQT-SC-310.2**: an RRQ for a missing protected file without `pqsid` also yields ERROR 2, not ERROR 1.

### PQT-REQ-311 · Key material is wiped

**Level.** MUST · **Origin.** PQ · **Part.** F3, F4 · **Feature.** PQ
**Requirement.** Shared secrets, session keys, and transfer keys shall be overwritten when the transfer, session, or handshake that holds them ends, by the provider's `wipe`: by F3 and F4 when their instance is wiped, and by F3's responder when an entry is replaced, evicted, or found dead by `pqt_hs_resp_expire`.  A secret a call computes and does not keep (a shared secret, a session key not stored, a confirmation key) shall be wiped by the provider's `wipe` before the call returns, on every path: a KEMINIT refused at a full table, and every error, included.  The driver's obligations, which say when each instance is wiped on every path, are in [`07-c-api.md`](07-c-api.md) §8.
**Source.** This design's: every key is wiped as soon as nothing needs it, on every path, failures included, as [`07-c-api.md`](07-c-api.md) §8 states.
**Criteria.**
- **PQT-SC-311.1**: after `*_wipe`, no key octet remains in the component's state; and every call, before it returns, wipes each buffer of its own that held a secret it did not keep, a refused KEMINIT included.
- **PQT-SC-311.2**: `pqt_hs_resp_expire` wipes exactly the entries dead at `now_ms`, and reports how many; `lookup` is unchanged.

### PQT-REQ-312 · Authentication is one-way, and the design says so

**Level.** MUST · **Origin.** PQ · **Part.** SYS · **Feature.** PQ
**Requirement.** Every statement of what the PQ layer provides shall say that the server is authenticated to the device and that the device is not authenticated to the server.
**Source.** This design's, so that no claim overstates the PQ layer: in [`06-design.md`](06-design.md) D-F3-2 only the server is authenticated, and nothing identifies the device.  [`01-conops.md`](01-conops.md) PQT-RR-06 records the consequence.
**Note.** For a firmware download this is a defensible choice: the image's integrity is the device's concern, and the signature protects it end to end.  It does mean the server cannot restrict which devices download which images.  [`01-conops.md`](01-conops.md) states the consequence.

---

## Integrity (F4)

### PQT-REQ-401 · DATA travels as ADATA, tagged over its block and payload

**Level.** MUST · **Origin.** PQ · **Part.** F4 · **Feature.** PQ
**Requirement.** In an authenticated transfer every DATA shall be sent as ADATA whose tag is the MAC, under the transfer's data key, of the block number and the payload.
**Source.** [`06-design.md`](06-design.md) D-F4-1 (the tag) and D-F2-2 (the ADATA format).  It is the defense against blocks altered in flight ([`01-conops.md`](01-conops.md) PQT-TS-01).
**Criteria.**
- **PQT-SC-401.1**: an ADATA with the right tag passes; one with a single changed payload octet is dropped.

### PQT-REQ-402 · ACK travels as AACK, tagged over its block

**Level.** MUST · **Origin.** PQ · **Part.** F4 · **Feature.** PQ
**Requirement.** In an authenticated transfer every ACK, including ACK 0, shall be sent as AACK whose tag is the MAC, under the transfer's ACK key, of the block number.
**Source.** [`06-design.md`](06-design.md) D-F4-1 (the tag) and D-F4-3 (the separate key).  It is the defense against ACKs altered or reflected in flight ([`01-conops.md`](01-conops.md) PQT-TS-01).
**Criteria.**
- **PQT-SC-402.1**: an AACK tagged under the data key is dropped.
**Note.** A forged ACK cannot corrupt the image, but it can push the sender ahead of the receiver and stall the transfer.  Tagging ACKs closes that, cheaply.

### PQT-REQ-403 · Nothing unverified reaches F1, and a failure leaves no trace

**Level.** MUST · **Origin.** PQ · **Part.** F4 · **Feature.** PQ
**Requirement.** An ADATA or AACK whose tag fails, a plain DATA or ACK, and a datagram from the peer that fails to decode shall be dropped: no event reaches F1, nothing is sent, and no timer changes.
**Source.** [`06-design.md`](06-design.md) D-F4-2.  It stops altered blocks, and plain DATA or ACK injected into an authenticated transfer ([`01-conops.md`](01-conops.md) PQT-TS-01, PQT-TS-02).
**Criteria.**
- **PQT-SC-403.1**: a dropped packet leaves F1's next action exactly what it would have been without it.

### PQT-REQ-404 · Repeated failures abort the transfer

**Level.** MUST · **Origin.** PQ · **Part.** F4 · **Feature.** PQ
**Requirement.** When dropped packets in one transfer reach PQT-PAR-07, F4 shall return ABORT, and the driver shall give F1 a CANCEL with code 2, so the transfer ends **aborted** with ERROR 2 sent to the peer.  A receiver that is dallying has already completed its transfer, and the CANCEL ends it **completed**, sending nothing ([`06-design.md`](06-design.md) D-F1-1).
**Source.** [`06-design.md`](06-design.md) D-F4-2.  A sustained stream of failures is treated as an attack and ended visibly; that an attacker can thereby end a transfer is an accepted residual risk ([`01-conops.md`](01-conops.md) PQT-RR-03).
**Criteria.**
- **PQT-SC-404.1**: the PQT-PAR-07th failure yields ABORT; the one before it yields DROP.
- **PQT-SC-404.2**: the limiting failure during the dally ends the transfer completed, sending nothing.

### PQT-REQ-405 · The authenticated protocol conservatively extends the base protocol

**Level.** MUST · **Origin.** PQ · **Part.** F4, F1 · **Feature.** PQ
**Requirement.** For every sequence of datagrams, the sequence of events F4 passes to F1 shall be a sequence F1 could receive in a base transfer.  When no datagram is forged, dropped, or altered beyond what the base protocol tolerates, F1's events and actions shall be exactly those of the base transfer under the same agreed parameters.
**Source.** This design's, so that one F1 serves base and authenticated transfers alike.  [`06-design.md`](06-design.md) D-F4-1 and D-F4-2 fix what F1 sees through F4.
**Criteria.**
- **PQT-SC-405.1**: every base-protocol F1 trace in the corpus that negotiates through an OACK and has no malformed datagram from the bound peer, with DATA and ACK replaced by correctly tagged ADATA and AACK and the PQ options added, is a valid trace of the authenticated composition.  (A trace without an OACK has no authenticated counterpart, since a PQ device refuses such a reply; a malformed datagram is answered with ERROR 4 by F1 alone and dropped by F4.)

### PQT-REQ-406 · Tag comparison takes constant time

**Level.** MUST · **Origin.** PQ · **Part.** F4, substrate · **Feature.** PQ
**Requirement.** Tag verification shall take time independent of the position of the first differing octet.
**Source.** [`01-conops.md`](01-conops.md) PQT-RR-13: a comparison whose time depends on where two tags differ makes forged tags easier to find.
**Note.** This is an implementation obligation.  A specification of F4 at the protocol level cannot express it, and should say so rather than pretend to.

### PQT-REQ-407 · The termination predicate excludes the tag

**Level.** MUST · **Origin.** PQ · **Part.** F2, F4 · **Feature.** PQ
**Requirement.** An ADATA's payload, for every purpose including PQT-REQ-205, shall be its octets between the block number and the tag.
**Source.** RFC 2348 (the block size counts data octets only).  The tag is this design's ([`06-design.md`](06-design.md) D-F2-2, D-F2-3).
**Criteria.**
- **PQT-SC-407.1**: at blksize 1428, an ADATA of 4 + 1428 + 32 octets is not final, and one of 4 + 1427 + 32 octets is.

---

## Firmware acceptance (F5)

### PQT-REQ-501 · Firmware travels in a fixed container

**Level.** MUST · **Origin.** PQ · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** A firmware image shall be a container of a 68-octet header, the payload, and a signature, laid out as `pqt_acceptance.h` and D-F5-1 state.
**Source.** [`06-design.md`](06-design.md) D-F5-1.  The container is this design's; no standard defines it.
**Criteria.**
- **PQT-SC-501.1**: a container whose total length is not 68 + payload length + signature length is malformed.
- **PQT-SC-501.2**: that sum is computed exactly, without wrapping: a 100-octet container whose header gives a payload length of 0xFFFFE170, for which the sum is 2³² + 100, is malformed.

### PQT-REQ-502 · The vendor's signature covers the header, and the header covers the payload

**Level.** MUST · **Origin.** PQ · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** The device shall accept only an image whose signature verifies, under the provisioned vendor key, over the label "PQT-v1 firmware" and the header, and whose payload hashes to the header's digest.
**Source.** [`06-design.md`](06-design.md) D-F5-1 and D-F5-2; the signature scheme is SLH-DSA (FIPS 205).  The signature is what a compromised update server cannot forge ([`01-conops.md`](01-conops.md) PQT-TS-04).
**Criteria.**
- **PQT-SC-502.1**: one changed payload octet yields DIGEST_MISMATCH.
- **PQT-SC-502.2**: one changed header octet yields BAD_SIGNATURE.
**Note.** The per-block tags of F4 say the server sent these bytes.  The signature says the vendor made them.  A compromised update server can do the first and not the second, which is why both exist.

### PQT-REQ-503 · The image is for this device

**Level.** MUST · **Origin.** PQ · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** The header's device class shall equal the device's.
**Source.** [`06-design.md`](06-design.md) D-F5-2, check 6.  One vendor key signs for every device class, so a valid signature does not say which class an image is for ([`01-conops.md`](01-conops.md) PQT-OS-04).
**Criteria.**
- **PQT-SC-503.1**: a correctly signed image for another class yields WRONG_DEVICE.

### PQT-REQ-504 · Versions only increase

**Level.** MUST · **Origin.** PQ · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** The header's version shall be strictly greater than the version of the running image.
**Source.** [`06-design.md`](06-design.md) D-F5-2, check 8.  A signature does not expire, so without this check an older signed image of a current epoch would still be accepted ([`01-conops.md`](01-conops.md) PQT-TS-03).
**Criteria.**
- **PQT-SC-504.1**: a correctly signed image of the running version yields NOT_NEWER.

### PQT-REQ-505 · The security epoch is never below the rollback floor

**Level.** MUST · **Origin.** PQ · **Part.** F5, F6 · **Feature.** UpdateAgent
**Requirement.** The header's security epoch shall be at least the device's rollback floor.
**Source.** [`06-design.md`](06-design.md) D-F5-2, check 7, and at boot D-F6-2.  The epoch is how the vendor retires images it once signed, and the floor is how the device remembers it ([`01-conops.md`](01-conops.md) PQT-OS-05).
**Criteria.**
- **PQT-SC-505.1**: a correctly signed, newer image for this device whose epoch is below the floor yields ROLLBACK.
**Note.** Version and epoch guard different things.  The version check compares the image with the running one, so it stops a downgrade from whatever runs now.  The floor is persistent, rises only on commit (PQT-REQ-606), and refuses an old image at install and at boot whatever runs.  A vendor raises the epoch only when every image below it must never run again, and ships ordinary updates without raising it, so that the previous image keeps its slot marked valid.  In v0.1 nothing boots that slot once the new image is committed: boot selection boots the pending or the active slot, or enters recovery ([`06-design.md`](06-design.md) D-F6-2).

### PQT-REQ-506 · Size is bounded before it is trusted

**Level.** MUST · **Origin.** PQ · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** F5 shall stop reading, and return TOO_LARGE, as soon as more octets than the device's `image_max` have arrived.
**Source.** [`06-design.md`](06-design.md) D-F5-2: check 2, and its closing paragraph on how F5 streams.  The bound is this design's, counted over the octets that arrive rather than any length an image or a peer states.
**Criteria.**
- **PQT-SC-506.1**: a stream one octet over `image_max` yields TOO_LARGE however it is chunked.

### PQT-REQ-507 · The judgment is a function, and its first reason is fixed

**Level.** MUST · **Origin.** PROJECT · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** The verdict shall depend only on the image octets, the trust anchors, the device state, and the transfer's completion, never on how the image was chunked.  When several reasons apply, the verdict shall be the first in the order of D-F5-2.
**Source.** [`06-design.md`](06-design.md) D-F5-2.  The order is this design's, so that an image wrong in several ways is rejected for one predictable reason ([`01-conops.md`](01-conops.md) PQT-OS-04 to PQT-OS-07).
**Criteria.**
- **PQT-SC-507.1**: one image fed whole and fed one octet at a time gets the same verdict.

### PQT-REQ-508 · Nothing is accepted from an incomplete transfer

**Level.** MUST · **Origin.** PQ · **Part.** F5 · **Feature.** UpdateAgent
**Requirement.** An image whose transfer did not end **completed** shall be rejected INCOMPLETE, whatever its contents.
**Source.** [`06-design.md`](06-design.md) D-F5-2, check 1.  A transfer can be cut short by loss or by a forged ERROR, and neither may lead to an install ([`01-conops.md`](01-conops.md) PQT-OS-03, PQT-TS-06).
**Criteria.**
- **PQT-SC-508.1**: a valid image delivered by a transfer that ended abandoned is rejected INCOMPLETE.

---

## Update agent (F6)

### PQT-REQ-601 · Updates are written only to the inactive slot

**Level.** MUST · **Origin.** PQ · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** The agent shall erase and write only the slot that is not active, and nothing past that slot's capacity.
**Source.** [`06-design.md`](06-design.md) D-F6-3, which also computes a chunk's end exactly, so that no end wraps back within the slot.  The active slot is what the device keeps booting when an install fails or loses power ([`01-conops.md`](01-conops.md) PQT-OS-03, PQT-OS-09).
**Criteria.**
- **PQT-SC-601.1**: no ERASE_SLOT or WRITE_SLOT names the active slot.
- **PQT-SC-601.2**: a CHUNK whose offset plus length exceeds the slot capacity, computed exactly, yields REPORT(TOO_LARGE) and no WRITE_SLOT: with a capacity of 2³² − 1 and 2³² − 2 octets written, a 4-octet chunk, whose end 2³² + 2 is 2 in 32-bit arithmetic, is too large.

### PQT-REQ-602 · The boot control record changes atomically

**Level.** MUST · **Origin.** PROJECT · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** The boot control record shall be kept in two copies.  Each write shall go to the copy that does not hold the current record, with a sequence number one greater.  On reading, the valid copy with the greater sequence number shall be the record.
**Source.** [`06-design.md`](06-design.md) D-F6-1.  It exists for a power loss in the middle of a record write ([`01-conops.md`](01-conops.md) PQT-OS-09), and works only because the check value detects a torn copy ([`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-07).
**Criteria.**
- **PQT-SC-602.1**: a write torn at any octet leaves the previous record current.

### PQT-REQ-603 · An image becomes pending only after acceptance, and active only after it runs

**Level.** MUST · **Origin.** PQ · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** The agent shall mark the slot invalid before erasing it; shall mark it valid and pending only after F5 accepts the image read back from it; shall reboot only after that record is written; and shall make it active only when the running image reports itself healthy.  It shall refuse to begin an install while an image is on trial.
**Source.** [`06-design.md`](06-design.md) D-F6-3, with the readback of D-F5-3.  Making an image active on its own health report rests on [`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-09.
**Criteria.**
- **PQT-SC-603.1**: the action order is WRITE_BCR(invalidate), ERASE_SLOT, WRITE_SLOT..., READBACK, WRITE_BCR(pending), REBOOT.
- **PQT-SC-603.2**: a REJECT verdict writes no pending record.
- **PQT-SC-603.3**: INSTALL_BEGIN while an image is on trial is answered BUSY_IN_TRIAL, with no storage action.

### PQT-REQ-604 · A trial is bounded, and a failed trial reverts

**Level.** MUST · **Origin.** PQ · **Part.** F6 (boot selector) · **Feature.** UpdateAgent
**Requirement.** The boot selector shall boot a pending slot only while its trial count is positive, and shall persist the decremented count before booting it.  When the count reaches zero it shall clear the pending slot, mark it invalid, and boot the active slot.  A trial is spent when its decrement is persisted, whether or not the image then runs.
**Source.** [`06-design.md`](06-design.md) D-F6-2.  An image that hangs or resets must not be tried forever ([`01-conops.md`](01-conops.md) PQT-OS-08).
**Criteria.**
- **PQT-SC-604.1**: boot selection chooses a pending image that never reports healthy exactly `trial_boots` times, persisting a decrement each time, and then never again.
**Note.** Chosen is not the same as run.  Power can fail after the selector persists a decrement and before control passes to the image, and that trial is spent all the same.  So the image runs at most `trial_boots` times, and possibly fewer.  Counting runs exactly would need the write and the hand-over to be one atomic step, which this ICD assumes of no device (D-F6-2).

### PQT-REQ-605 · Power loss never leaves the device without a bootable accepted image

**Level.** MUST · **Origin.** PQ · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** After a power loss at any point in any sequence of agent actions, including in the middle of a storage write, the boot selector shall choose a slot that holds an image F5 accepted, unless no such image existed before the update began.
**Source.** [`01-conops.md`](01-conops.md) PQT-OS-09.  [`06-design.md`](06-design.md) D-F6-3 says why its order meets it, under [`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-07.
**Criteria.**
- **PQT-SC-605.1**: for each prefix of the install sequence, losing power and booting selects a valid slot.

### PQT-REQ-606 · The rollback floor rises only on commit

**Level.** MUST · **Origin.** PQ · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** The floor shall be raised to the committed image's epoch when, and only when, a trial image is made active; the other slot shall then be marked invalid if its epoch is below the new floor.
**Source.** [`06-design.md`](06-design.md) D-F6-3, the commit.  A floor raised before commit could leave the old image below it when a trial fails ([`01-conops.md`](01-conops.md) PQT-OS-08).
**Criteria.**
- **PQT-SC-606.1**: a pending image that fails its trial leaves the floor unchanged.
- **PQT-SC-606.2**: a commit raises the floor to the committed image's epoch, and marks the other slot invalid exactly when its epoch is below the new floor.

### PQT-REQ-607 · Boot selection is a function of the stored record

**Level.** MUST · **Origin.** PROJECT · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** The slot booted shall depend only on the two stored copies of the record.  With no valid copy, or with an active slot that is not valid at or above the floor once any pending slot has been tried or cleared, the selector shall enter recovery rather than guess.  It shall not fall back to the other slot, which v0.1 never boots once its image has been superseded ([`06-design.md`](06-design.md) D-F6-2).
**Source.** [`06-design.md`](06-design.md) D-F6-2.  Entering recovery rather than guessing is this design's.
**Criteria.**
- **PQT-SC-607.1**: two invalid copies select recovery.
- **PQT-SC-607.2**: boot selection on a record whose `seq` is 2³² − 1 writes nothing and does not boot the pending slot.
- **PQT-SC-607.3**: boot selection on a record whose `seq` is 2³² − 2 does not boot a bootable pending slot: it clears it, writes the record with `seq` 2³² − 1, and boots the active slot, which is then the only `booted_slot` that `START` accepts.

### PQT-REQ-608 · The agent never acts on an unconfirmed storage write

**Level.** MUST · **Origin.** PROJECT · **Part.** F6 · **Feature.** UpdateAgent
**Requirement.** The agent shall have at most one storage action outstanding, and shall emit the next only once the last is complete.  STORAGE_DONE completes ERASE_SLOT, WRITE_SLOT, and WRITE_BCR; VERDICT completes READBACK, because the driver completes a read-back by passing on F5's verdict on what it read, and a read-back whose read fails the driver completes with STORAGE_DONE and `storage_ok` 0.  A failed storage action shall end the install with STORAGE_FAILED.  If the action that failed was the install's first record write, which marks the target slot invalid, the previous record stays current and the slot is untouched; once that write is confirmed, the target slot stays recorded invalid whatever fails after it.
**Source.** [`06-design.md`](06-design.md) D-F6-3: one storage action outstanding at a time, the event that completes each, and a record believed current only once its write is confirmed.
**Criteria.**
- **PQT-SC-608.1**: STORAGE_DONE with `storage_ok` 0 after ERASE_SLOT yields REPORT(STORAGE_FAILED) and no further storage action.
- **PQT-SC-608.2**: With READBACK outstanding, STORAGE_DONE with `storage_ok` 1 yields `PQT_E_STATE` and changes nothing, and VERDICT(ACCEPT) completes the READBACK, yielding the WRITE_BCR that marks the target slot pending.
- **PQT-SC-608.3**: With READBACK outstanding, STORAGE_DONE with `storage_ok` 0 yields REPORT(STORAGE_FAILED) and no further action, the target slot stays recorded invalid, and the next INSTALL_BEGIN starts a new install.

---

## Whole system (SYS)

### PQT-REQ-901 · Protocol components perform no I/O

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** F1 to F6 shall read no clock, touch no socket or file, and draw no randomness.  Time, received datagrams, storage completions, and fresh randomness shall be inputs; sending, storing, and timers shall be outputs.
**Source.** This design's.  [`07-c-api.md`](07-c-api.md) §6 gives each step function its shape, one event in and a list of actions out, and §8 puts the clock, the network, and storage in the drivers.
**Derived from.** AP-004.
**Note.** This is what makes each part a function a formal model can describe, and it is why the same trace can judge a TLA+ specification, a Lean model, and a Rust implementation alike.

### PQT-REQ-902 · Every action that sends names its destination

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** Every action that sends a packet shall carry its destination endpoint as a field.
**Source.** This design's.  It is how an ERROR 5 reaches a foreign datagram's source rather than the peer (PQT-REQ-202); [`06-design.md`](06-design.md) D-F1-5 gives each ERROR's destination.
**Derived from.** AP-010.

### PQT-REQ-903 · Randomness is an input

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** Every random value a part uses (TIDs, nonces, KEM encapsulation randomness) shall be supplied by the driver as an argument, so that each part is deterministic and each trace has one meaning.
**Source.** This design's, for the reason the requirement gives.  What the driver supplies must be fresh and unpredictable ([`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-02).

### PQT-REQ-904 · Every resource has a bound computable from the build

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** Every part's state size shall be computable from the build parameters alone, and no part shall allocate memory.
**Source.** [`07-c-api.md`](07-c-api.md) §3: no part allocates, and every state size is a function of build parameters only.  It is why a KEMINIT flood cannot exhaust the server's memory ([`01-conops.md`](01-conops.md) PQT-TS-05).
**Derived from.** SL-REQ-020, SL-REQ-021.

### PQT-REQ-905 · No undefined behavior is reachable from peer input

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** No sequence of datagrams shall cause any part to read or write out of bounds, overflow unchecked arithmetic, or stop without returning, in whatever language it is written.
**Source.** This design's: every datagram may come from an adversary ([`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-10), and a part may be written in any language ([`07-c-api.md`](07-c-api.md) §1).
**Derived from.** SL-REQ-040, SL-REQ-041, SL-REQ-042.

### PQT-REQ-906 · Parts compose through the C ABI

**Level.** MUST · **Origin.** PROJECT · **Part.** SYS · **Feature.** Core
**Requirement.** Every part shall export exactly the functions its header declares, with the C calling convention, under the rules of [`07-c-api.md`](07-c-api.md), so that a composition may take each part from a different language.
**Source.** [`07-c-api.md`](07-c-api.md) §1 (the calling convention) and §7 (the symbols each part exports, and composition).
**Criteria.**
- **PQT-SC-906.1**: `tools/check-c-api.sh` passes.
- **PQT-SC-906.2**: replacing any one part's library by another implementation of the same header changes no other part.

---

## Criteria no single-part trace witnesses

The corpus witnesses 125 of the 137 criteria.  A trace is one run of one part, on inputs someone chose, judged by the outputs the part produces ([`../traces/README.md`](../traces/README.md)).  The twelve criteria below cannot be judged that way, for one of four reasons:

- they hold for every input, not for inputs someone chose (PQT-SC-102.2, PQT-SC-106.2);
- they concern memory, which no output shows (PQT-SC-301.1, PQT-SC-311.1);
- they concern the driver, which no header specifies and no trace subject runs (PQT-SC-201.2, PQT-SC-213.1, PQT-SC-216.1, PQT-SC-235.1);
- they concern a build, a link, or this document (PQT-SC-212.3, PQT-SC-235.3, PQT-SC-906.1, PQT-SC-906.2).

They are obligations all the same, and they are where a group's tool can establish something the corpus cannot.  A group that claims one should say how it covered it and what its evidence leaves out ("Reporting a claim", below).

Four more criteria, PQT-SC-205.4, PQT-SC-403.1, PQT-SC-405.1, and PQT-SC-407.1, are witnessed, but only by traces of the `pq_endpoint` composition subject: a group needs F1 and F4, or a model of both, to judge them.

| Criterion | Concerns | Ways to cover it |
|---|---|---|
| PQT-SC-102.2, PQT-SC-106.2 | the decoder, over every datagram | proof of absence of run-time errors; a verified parser generator; bounded model checking; fuzzing under a sanitizer |
| PQT-SC-201.2, PQT-SC-213.1, PQT-SC-216.1 | the server driver | a model of the driver loop, model checked; a test of the real driver over loopback |
| PQT-SC-212.3 | this document, and every specification derived from it | inspection; stating the property and refuting it |
| PQT-SC-235.1 | the driver, at startup | a test with one part built differently; a small exhaustive model; a proof of the check |
| PQT-SC-235.3 | F3's own build, against its configuration | a test with the feature bit set and clear; a proof of the init precondition |
| PQT-SC-301.1 | the trust anchors, across every event | the type system or flow analysis of the part's language; frame conditions; a test that hashes the anchors around every step |
| PQT-SC-311.1 | an instance's memory after a wipe, and a call's own buffers when it returns | a test that scans the instance's memory; a test provider that records what it writes and wipes; a proof of the wipe's postcondition, checked on the object code |
| PQT-SC-906.1 | the headers, and each part's library | `make check`; linking the part in the skeleton's place |
| PQT-SC-906.2 | two compositions that differ in one part | rebuilding one part only, and running the corpus on both; a symbol check |

### PQT-SC-102.2 and PQT-SC-106.2: the decoder stays inside the datagram

**The criteria.**  No request shape causes a read outside the datagram (102.2).  Every span the decoder returns lies wholly inside the datagram (106.2).

**Why no trace.**  A trace shows the decoder's result on one datagram.  These criteria hold for every datagram, and a read past the end of the buffer shows in no result: a decoder that reads one octet too many can return the right packet on every trace in the corpus.

**Ways to cover them.**

- *Proof of absence of run-time errors.*  State the precondition, that the datagram is `len` readable octets, and prove that no access falls outside it: SPARK's flow analysis and proof do this for Ada; Frama-C's WP, with the RTE plug-in generating the obligations, does it for C; in Dafny, Verus, and Creusot every array access is a proof obligation already.  For 106.2, add a postcondition on each `pqt_bytes` in the result: its start is no earlier than the datagram's, and its end no later.
- *A verified parser generator.*  EverParse generates C parsers proved memory safe and correct against their format description.  A `pqt_decode` built on one inherits that proof for the parsing it does, provided the code around the parser is checked too.
- *Bounded model checking.*  CBMC or ESBMC for C, and Kani for Rust, check every datagram up to a length bound.  The result is a proof up to the bound, not beyond it; say which bound.
- *Equivalence to a specification.*  SAW can prove a C or LLVM decoder equivalent to a Cryptol specification, one datagram length at a time, and checks every memory access while doing so.
- *Fuzzing.*  libFuzzer or AFL++, with AddressSanitizer, finds reads outside the buffer on the inputs it tries.  For 106.2 the harness asserts the span bounds on every result.  Fuzzing is evidence, not proof: report the time, the coverage reached, and the inputs it started from (the F2 traces' datagrams make good ones).
- *A memory-safe language.*  In safe Rust, or in SPARK with checks on, an out-of-bounds read becomes a run-time failure rather than a silent one.  That turns 102.2 and 106.2 into PQT-SC-106.1, that the decoder returns on every datagram, which still needs one of the methods above.

### PQT-SC-201.2, PQT-SC-213.1, and PQT-SC-216.1: what the server driver decides

**The criteria.**  Two consecutive transfers use different responder TIDs (201.2).  A broadcast request produces no packet and no machine (213.1).  A retransmitted RRQ, while its transfer is live, creates no second machine (216.1).

**Why no trace.**  The server driver owns the sockets, chooses each new TID, sees the address a datagram was sent to, and decides when to create an F1 machine ([`05-architecture.md`](05-architecture.md), [`07-c-api.md`](07-c-api.md) §8).  No part makes these decisions, so no trace of a part can show them: F1 never sees the port it was given, a broadcast address, or the duplicate request the driver discarded.  No header specifies the driver: [`07-c-api.md`](07-c-api.md) §8 describes its loop, and each group that builds a server writes its own.

Each criterion asks something specific of that driver:

- 201.2 needs the driver to remember the last TID it used.  An operating system that assigns an ephemeral port may hand back the port it has just released, so a driver that binds port 0 and takes what it gets does not meet 201.2 by itself.
- 213.1 needs the driver to know the address each request was sent to, which a plain `recvfrom` does not report: on Linux `IP_PKTINFO`, and on the BSDs and macOS `IP_RECVDSTADDR`, deliver it.
- 216.1 needs the driver to keep its live transfers keyed by source endpoint and request, and to look a request up before creating a machine for it.

**Ways to cover them.**

- *A model of the driver loop.*  TLA+, P, or Alloy: the driver's table of live transfers, its TID choice, and a network that loses, duplicates, and reorders datagrams.  The three criteria become invariants: at most one live machine per source endpoint and request; no packet sent and no machine created for a request to a broadcast address; the TID of each transfer differs from the one before it.  A model of the driver is, in effect, a trace subject the corpus does not have, and its traces would be a welcome contribution.
- *A test of the real driver.*  Over loopback or a test network: send one RRQ twice before acknowledging the first DATA, and count the streams of DATA that come back; send a request to the test interface's broadcast address, and see nothing come back; run two transfers in a row, and compare the source ports of their first replies.
- *A proof.*  For a driver written in a verifying language, the invariants above as loop invariants of its main loop.

### PQT-SC-212.3: a property no one may state

**The criterion.**  No property of the form "the transfer completes or the initiator learns that it did not" is stated anywhere, because it is false for TFTP by design.

**Why no trace.**  It constrains this document, and every specification written from it, not any run.

**Ways to cover it.**

- *Inspection.*  Review the ICD, and your own specification, for any property of that form, including disguised ones, such as an invariant that an `abandoned` initiator's transfer did not complete.
- *Refutation.*  State the property and have a tool show that it fails.  The counterexample is a pair of runs the initiator cannot tell apart.  Take a WRQ, in which the initiator sends the last DATA, and lose every datagram after it, in both directions.  In one run that DATA arrived, and the server completes; in the other it was lost, and the server does not.  The initiator observes the same things in both, exhausts its retransmissions, and ends `abandoned` in both.  A model checker over a model of F1 with a lossy network finds such a pair; a proof assistant can prove that the pair exists.  Either is stronger evidence for 212.3 than inspection alone.

### PQT-SC-235.1 and PQT-SC-235.3: the agreement check, and F3's feature field

**The criteria.**  Every component of a composition reports equal values in every field of `pqt_build_params` but `api_version`, the same MAJOR version in it, and a features word that meets every constraint of [`04-product-line.md`](04-product-line.md) (235.1).  `pqt_hs_resp_init` refuses a `refuse_when_full` that differs from F3's own RefuseWhenFull bit (235.3).

**Why no trace.**  The driver performs the agreement check once, before any part takes a step ([`07-c-api.md`](07-c-api.md) §7).  A trace begins after startup, and every trace runs one part.  An `hs_responder` trace states F3's build in `setup.build`, and the validator requires its `refuse_when_full` to agree, since initialization is not a step a trace can show.  F1's counterpart, PQT-SC-235.2, is a refusal at `START`, and PQT-TR-F1-048 and PQT-TR-F1-049 witness it.

**Ways to cover them.**

- *A test.*  Build one part with one parameter changed, for example a different `blksize_max` or one feature bit more, and see the composition refuse to start; build them alike, and see it start.  Change `api_version`'s MINOR alone, and see it start.  Report RefuseWhenFull without PQ from every part, and see it refuse.  For 235.3, build F3 with and without RefuseWhenFull, and initialize each with both values of the field.
- *A small exhaustive model.*  In Alloy, a composition is a set of components, each reporting a record of parameters; check that every composition the driver accepts has equal parameters and an admissible features word, within a scope that covers every field.
- *A proof.*  The check is a handful of comparisons; prove that the driver's startup refuses unless they all hold.  For 235.3, prove `pqt_hs_resp_init`'s precondition against F3's own `info`.

### PQT-SC-301.1: the trust anchors never change

**The criterion.**  No event of any part changes `pqt_trust_anchors`.

**Why no trace.**  The anchors are an input to F3 (`pqt_hs_start`) and F5 (`pqt_accept_begin`), which keep a pointer to them, not an output of either, and a trace shows outputs.  The criterion also quantifies over every event of every part, which no finite corpus covers.

**Ways to cover it.**

- *The types.*  The headers pass the anchors only through a `const` pointer, and `tools/check-c-api.sh` compiles them.  In C that is a statement of intent, since a cast can remove `const`; a C implementation needs a check that none does, or a proof.
- *Frame conditions.*  Frama-C `assigns` clauses that do not mention the anchors, proved by WP; Dafny `modifies` clauses that do not include them.
- *The language.*  In SPARK an `in` parameter cannot be written, and flow analysis proves it.  In Rust a shared reference cannot be written through except by unsafe code, which Miri can check on the corpus runs.  In Lean, F*, or Dafny models, the anchors are values, not state; the obligation moves to the boundary where extracted code meets the C caller.
- *A test.*  Hash the anchors before and after every step of every corpus trace that passes them.

### PQT-SC-311.1: keys are gone after a wipe

**The criterion.**  After `*_wipe`, no key octet remains in the component's state; and every call, before it returns, wipes each buffer of its own that held a secret it did not keep, a refused KEMINIT included.

**Why no trace.**  After a wipe every call on the instance returns `PQT_E_STATE` (07-c-api.md §8), whatever its memory holds.  A part that skips the overwrite produces the same outputs as one that does it, and a refused KEMINIT produces no output at all.

**Ways to cover it.**

- *A test that scans memory.*  The caller provides every instance's memory ([`07-c-api.md`](07-c-api.md) §2), so a test can read it.  Run a handshake or a transfer with a test crypto provider whose keys are distinctive patterns, call the `*_wipe` function, and search the instance's memory for any octet run of any key.  Do the same for a responder entry that is replaced, evicted, or expired (PQT-REQ-311, D-F3-4).
- *A proof, checked on the object code.*  A postcondition on each wipe that every key field is zero can be proved in SPARK, in Frama-C, or over a model in Dafny.  A compiler may still delete the overwrite as a dead store, so the proof covers the source, not the binary.  Use a wipe that the compiler must keep (`memset_s`, `explicit_bzero`, a `volatile` loop, Rust's `zeroize`), and check the object code: SAW over the LLVM bitcode, or the disassembly.
- *A recording provider.*  A test crypto provider can log every buffer it writes a secret into (`kem_decaps`, the key schedule's outputs) and every buffer passed to its `wipe`.  At each return from F3 or F4, every logged buffer outside the instance's state must have been wiped since it was written.  Run it on the corpus, and on a KEMINIT refused at a full table (PQT-TR-F3-020's third step).
- *A model.*  Keys as a state variable with a liveness flag, and an invariant that no instance in an ended state holds a live key.

311.1 concerns the component's state and the buffers it declares.  Copies a compiler makes in registers or spill slots, and copies inside the crypto provider, are outside it; a group that claims more should say so.

### PQT-SC-906.1 and PQT-SC-906.2: composition through the ABI

**The criteria.**  `tools/check-c-api.sh` passes (906.1).  Replacing any one part's library by another implementation of the same header changes no other part (906.2).

**Why no trace.**  Both are properties of building and linking: 906.1 of the headers and the libraries, 906.2 of two compositions compared.  A trace runs one part, already built.

**Ways to cover them.**

- *906.1.*  `make check` runs the script on the headers and the skeleton.  For a group's own part, the corresponding evidence is that its library links in step 3 in place of the skeleton's object for that part: it defines every function its header declares, once, and exports no other `pqt_` symbol.  A part in a language other than C should also check its record layouts against the C compiler's ([`07-c-api.md`](07-c-api.md) §9).
- *906.2.*  Build two compositions that differ only in one part's library, without rebuilding the others, so that their libraries are byte-identical in both; run the corpus on both.  List each library's symbols (`nm`): each exports only its own header's functions and imports none of another part's.  Together with the architecture's rule that no part calls another ([`05-architecture.md`](05-architecture.md)), that is the argument.

### Reporting a claim

For any of these criteria, a claim should say:

1. the criterion;
2. what was established: proved, model checked to a bound, tested, or inspected;
3. over which inputs: all of them, those up to a stated bound, or those a fuzzer or test tried;
4. for which build and target: the parameters `pqt_build_params` reports, and the target triple;
5. with which tool and version;
6. what the evidence leaves out.

<!--
Local Variables:
auto-fill-function: nil
End:
-->