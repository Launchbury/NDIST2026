# ICD Layer 6: Design

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

The decisions that turn the requirements of [`03-requirements.md`](03-requirements.md) into one behavior.  Where a requirement leaves a choice open, the choice is made here, once, and named `D-<part>-<n>` so that requirements, headers, and traces can cite it.

This layer is prose and tables.  It fixes behavior exactly enough that every trace in [`../traces/`](../traces/) has one meaning, and it stops there: it is not a formal specification, and writing one for each part is the workshop's exercise.

## Notation

| Notation | Meaning |
|---|---|
| `a ‖ b` | concatenation of octet strings |
| `be16(x)`, `be32(x)` | `x` as 2 or 4 octets, most significant first |
| `u8(x)` | `x` as one octet |
| `LP(x)` | `be16(len x) ‖ x` |
| `"text"` | the ASCII octets of `text`, with no terminating zero |
| `lower(x)` | `x` with ASCII `A`..`Z` mapped to `a`..`z` |
| `x[i..j)` | octets `i` to `j − 1` of `x` |
| `H`, `KDF`, `MAC` | the crypto provider's hash, key derivation, and MAC ([`c-api/include/pqtftp/pqt_crypto.h`](c-api/include/pqtftp/pqt_crypto.h)) |
| `div` | integer division, rounding toward zero |

A **step** is one call into a part: one event in, a list of actions out.  The list is ordered, and the driver performs the actions in that order.  Where this document gives an action list, a conforming part emits exactly that list.

---

## F2: Codec

### D-F2-1 · Base wire formats

As RFC 1350, RFC 2347, RFC 2348, and RFC 2349 give them.  Integers are big-endian.

| Packet | Octets |
|---|---|
| RRQ, WRQ | `be16(1 or 2) ‖ filename ‖ 0 ‖ mode ‖ 0 ‖ (name ‖ 0 ‖ value ‖ 0)*` |
| DATA | `be16(3) ‖ be16(block) ‖ payload` |
| ACK | `be16(4) ‖ be16(block)` |
| ERROR | `be16(5) ‖ be16(code) ‖ message ‖ 0` |
| OACK | `be16(6) ‖ (name ‖ 0 ‖ value ‖ 0)+` |

### D-F2-2 · PQ wire formats

The four opcodes are this design's.  They are not registered with IANA, and they lie well clear of the assigned range so that a peer without the PQ feature reports them as unknown opcodes rather than misreading them.  Each is its packet's name in ASCII, so a hex dump of a capture reads `KI`, `KR`, `AD`, or `AA` where the opcode sits.

| Packet | Octets | Length |
|---|---|---|
| KEMINIT | `be16(0x4B49) ‖ u8(1) ‖ u8(1) ‖ N ‖ ct` | exactly 1124: `N` is the 32-octet device nonce, `ct` the 1088-octet KEM ciphertext |
| KEMREPLY | `be16(0x4B52) ‖ u8(1) ‖ u8(1) ‖ sid ‖ confirm` | exactly 44: `sid` is 8 octets, `confirm` 32 |
| ADATA | `be16(0x4144) ‖ be16(block) ‖ payload ‖ tag` | 36 to 36 + blksize: `tag` is the last 32 octets |
| AACK | `be16(0x4141) ‖ be16(block) ‖ tag` | exactly 36 |

The two octets after a handshake opcode are the handshake version and the suite.  Both are 1 in this version.

### D-F2-3 · Decode order

`pqt_decode` reports the first failure it meets reading the datagram from the front.  The checks, in order:

1. Length 0: `EMPTY`.  Length 1: `SHORT_HEADER`.
2. The opcode is not one of the six base opcodes, nor (when `pq_enabled`) one of the four PQ opcodes: `UNKNOWN_OPCODE`.
3. By opcode:

| Opcode | Checks, in order |
|---|---|
| RRQ, WRQ | length > 512: `REQUEST_TOO_LONG`; no zero after the filename: `UNTERMINATED_FILENAME`; filename empty: `EMPTY_FILENAME`; no zero after the mode: `UNTERMINATED_MODE`; then the option list (below) |
| DATA | length < 4: `SHORT_HEADER`; payload longer than `max_payload`: `PAYLOAD_TOO_LONG` |
| ACK | length < 4: `SHORT_HEADER`; length > 4: `BAD_LENGTH` |
| ERROR | length < 4: `SHORT_HEADER`; no zero after the message: `UNTERMINATED_MESSAGE`; octets after that zero: `TRAILING_BYTES` |
| OACK | length 2: `EMPTY_OACK`; then the option list |
| KEMINIT, KEMREPLY | length < 4: `SHORT_HEADER`; version or suite not 1: `BAD_HS_VERSION`; length not exactly 1124 or 44: `BAD_LENGTH` |
| ADATA | length < 4: `SHORT_HEADER`; length < 36: `BAD_LENGTH`; payload (length − 36) longer than `max_payload`: `PAYLOAD_TOO_LONG` |
| AACK | length < 4: `SHORT_HEADER`; length not 36: `BAD_LENGTH` |

The option list is read pair by pair until the datagram ends.  For each pair: if `max_options` pairs have already been read (and so at least one octet remains), `TOO_MANY_OPTIONS`, before anything about the new pair is examined; no zero after the name: `INCOMPLETE_OPTION`; name empty: `EMPTY_OPTION_NAME`; name equal, ignoring ASCII case, to an earlier name: `DUPLICATE_OPTION`; no zero after the value: `INCOMPLETE_OPTION`.  An empty value is not a decode failure.  An empty mode is not a decode failure either; F1 refuses it (D-F1-4).

Any 16-bit ERROR code decodes.  Only 0 to 8 may be encoded.

### D-F2-4 · What decoding preserves

A decoded packet's spans point into the datagram.  Option names and the mode keep the case they arrived in; comparison ignores it.  Encoding writes fields in the order of D-F2-1 and D-F2-2, so the round trip of PQT-REQ-107 is exact.

`pqt_encode` refuses, with `PQT_E_INVALID_ARGUMENT` and `out->len` 0, every packet whose encoding would not decode back to the same packet under the most permissive limits (`max_payload` 65464, `max_options` 16, `pq_enabled` 1): an ERROR code above 8, a zero octet inside a string, an empty filename or option name, duplicate option names, more than 16 options, an empty OACK, a request over 512 octets, a DATA or ADATA payload over 65464 octets, a KEMINIT or KEMREPLY whose version or suite is not 1, or a PQ field of the wrong length.

---

## F1: Transfer

### D-F1-1 · The transfer machine

One machine runs one transfer at one endpoint.  Its states:

| State | Meaning | Last packet sent, retransmitted on timeout |
|---|---|---|
| `REQ` | initiator: request sent, peer not yet bound | the request |
| `OACK_SENT` | responder of a read: OACK sent, awaiting ACK 0 | the OACK |
| `FETCH(n)` | sender: waiting for the driver to supply block `n`; no timer armed | none |
| `SENT(n)` | sender: DATA `n` sent, awaiting ACK `n` | DATA `n` |
| `RECV(n)` | receiver: awaiting DATA `n` | ACK `n − 1`, or the OACK (responder of a write, `n` = 1) |
| `DALLY(n)` | receiver: final DATA `n` acknowledged | ACK `n`, resent only on a repeat of DATA `n` |
| `ENDED` | DONE has been emitted; every further call returns `PQT_E_STATE` | none |

**Starting.**

| Start | Actions | Next state |
|---|---|---|
| initiator | `SEND(request)`, `SET_TIMER(rto)` | `REQ` |
| responder, read, OACK | `SEND(OACK)`, `SET_TIMER(rto)` | `OACK_SENT` |
| responder, read, no OACK | `REQUEST_DATA(1)` | `FETCH(1)` |
| responder, write, OACK | `SEND(OACK)`, `SET_TIMER(rto)` | `RECV(1)` |
| responder, write, no OACK | `SEND(ACK 0)`, `SET_TIMER(rto)` | `RECV(1)` |

**The initiator's first reply.**  In `REQ`, the replies the machine expects are an ERROR, an OACK, and DATA block 1 (read) or ACK block 0 (write).  Every step that takes one of these begins with `BIND_PEER(source)`.  Any other packet, and any malformed datagram, from the server's address is ignored and binds nothing.

| In `REQ`, receiving | Actions | Next state |
|---|---|---|
| OACK, and the OACK check (D-F1-6) accepts, read | `BIND_PEER`, `NEGOTIATED(agreed)`, `SEND(ACK 0)`, `SET_TIMER(rto)` | `RECV(1)` |
| OACK, and the check accepts, write | `BIND_PEER`, `NEGOTIATED(agreed)`, `CANCEL_TIMER`, `REQUEST_DATA(1)` | `FETCH(1)` |
| OACK, and the check rejects | `BIND_PEER`, `SEND(ERROR 8)`, `CANCEL_TIMER`, `DONE(aborted, 8)` | `ENDED` |
| DATA 1 (read) or ACK 0 (write), `pq_required` is 1 | `BIND_PEER`, `SEND(ERROR 8)`, `CANCEL_TIMER`, `DONE(aborted, 8)` | `ENDED` |
| DATA 1, `pq_required` is 0 | `BIND_PEER`, `NEGOTIATED(defaults)`, then as `RECV(1)` receiving DATA 1 | as `RECV(1)` |
| ACK 0, `pq_required` is 0 | `BIND_PEER`, `NEGOTIATED(defaults)`, `CANCEL_TIMER`, `REQUEST_DATA(1)` | `FETCH(1)` |
| ERROR | `BIND_PEER`, `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |

`defaults` is blksize 512, no timeout, no tsize, no PQ, nothing accepted.  When DATA 1 is the first reply, the step takes one round-trip sample, from the request (D-F1-3), and none from the `RECV(1)` part of the row.

While the initiator is in `REQ`, the TID check classifies a datagram from the server's address, whatever its port, as `FIRST`, and a datagram from any other address as `FOREIGN`, which gets ERROR 5 like any foreign datagram.  `NEGOTIATED` always precedes the first `SEND` that follows negotiation, so that a PQ driver keys F4 before that packet leaves (D-F4-1).

**The sender** (responder of a read, initiator of a write).  `final(n)` means the payload of DATA `n` was shorter than the agreed blksize.

| State | Receiving | Actions | Next state |
|---|---|---|---|
| `OACK_SENT` | ACK 0 | `CANCEL_TIMER`, `REQUEST_DATA(1)` | `FETCH(1)` |
| `FETCH(n)` | `DATA_READY(n, data)`, within the ceilings of D-F1-8 | `SEND(DATA n)`, `SET_TIMER(rto)` | `SENT(n)` |
| `FETCH(n)` | `DATA_READY(n, data)`, beyond a ceiling | `SEND(ERROR 3)`, `CANCEL_TIMER`, `DONE(aborted, 3)` | `ENDED` |
| `FETCH(n)` | `SOURCE_ERROR(code)` | `SEND(ERROR code)`, `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |
| `SENT(n)` | ACK `n`, not `final(n)` | `CANCEL_TIMER`, `REQUEST_DATA(n + 1)` | `FETCH(n + 1)` |
| `SENT(n)` | ACK `n`, `final(n)` | `CANCEL_TIMER`, `DONE(completed)` | `ENDED` |
| `SENT(n)` | ACK `m`, `m ≠ n` | none | `SENT(n)` |

The last row is the whole of PQT-REQ-206.  A duplicate ACK, an ACK from the past, and an ACK from the future all cause nothing.

**The receiver** (initiator of a read, responder of a write).

| State | Receiving | Actions | Next state |
|---|---|---|---|
| `RECV(n)` | DATA `n`, within the ceilings of D-F1-8, not final | `DELIVER(n, payload)`, `SEND(ACK n)`, `SET_TIMER(rto)` | `RECV(n + 1)` |
| `RECV(n)` | DATA `n`, within the ceilings, final | `DELIVER(n, payload)`, `SEND(ACK n)`, `SET_TIMER(dally_ms)` | `DALLY(n)` |
| `RECV(n)` | DATA `n`, beyond a ceiling | `SEND(ERROR 3)`, `CANCEL_TIMER`, `DONE(aborted, 3)` | `ENDED` |
| `RECV(n)`, `n ≥ 2` | DATA `n − 1` | `SEND(ACK n − 1)` | `RECV(n)` |
| `RECV(n)` | DATA `m`, any other `m` | none | `RECV(n)` |
| `RECV(n)` | `SINK_ERROR(code)` | `SEND(ERROR code)`, `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |
| `DALLY(n)` | DATA `n` | `SEND(ACK n)` | `DALLY(n)` |
| `DALLY(n)` | the dally timer | `CANCEL_TIMER`, `DONE(completed)` | `ENDED` |
| `DALLY(n)` | ERROR | `CANCEL_TIMER`, `DONE(completed, code)` | `ENDED` |
| `DALLY(n)` | `CANCEL` | `CANCEL_TIMER`, `DONE(completed, code)` | `ENDED` |
| `DALLY(n)` | `SINK_ERROR(code)` | `SEND(ERROR code)`, `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |
| `DALLY(n)` | any other packet, malformed datagrams included | none | `DALLY(n)` |

Resending an ACK, in `RECV` or `DALLY`, leaves the timer as it was (PQT-REQ-207).

In `DALLY` the transfer has succeeded once the final block is stored: the receiver holds every block and has acknowledged the last.  An ERROR or a CANCEL arriving then ends the dally early and does not turn a completed transfer into an aborted one.  A CANCEL in `DALLY` sends nothing: the peer is owed no ERROR for a transfer that succeeded.  That includes the CANCEL(2) of F4's failure limit (D-F4-2).

`SINK_ERROR` in `DALLY` is the one exception.  The machine enters `DALLY` in the same step that emits the final `DELIVER`, and the driver performs `DELIVER` before the `SEND(ACK n)` that follows it (07-c-api.md §8).  If storing that block fails, the driver performs neither the ACK nor the timer, and gives F1 `SINK_ERROR(3)`: the final block was never stored or acknowledged, so the transfer did not complete, and the receiver sends ERROR 3 and ends aborted.  The driver events `DATA_READY` and `SOURCE_ERROR` are precondition failures in `DALLY`, as D-F1-2 says, not "other packets".

**In every state but `DALLY` and `ENDED`:**

| Receiving | Actions | Next state |
|---|---|---|
| ERROR from the peer | `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |
| a malformed datagram from the bound peer | `SEND(ERROR 4)`, `CANCEL_TIMER`, `DONE(aborted, 4)` | `ENDED` |
| `CANCEL(code)`, peer bound | `SEND(ERROR code)`, `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |
| `CANCEL(code)`, in `REQ` | `CANCEL_TIMER`, `DONE(aborted, code)` | `ENDED` |
| the armed timer, retransmissions left | `SEND(last packet)`, `SET_TIMER(rto)` after backoff (D-F1-3) | unchanged |
| the armed timer, retransmissions exhausted, peer bound | `SEND(ERROR 0)`, `CANCEL_TIMER`, `DONE(abandoned, 0)` | `ENDED` |
| the armed timer, retransmissions exhausted, in `REQ` | `CANCEL_TIMER`, `DONE(abandoned, 0)` | `ENDED` |

Every `DONE` is immediately preceded by `CANCEL_TIMER`, whether or not a timer is armed, so that a driver never has to work out which.

`DONE`'s `error_code` is the code of the ERROR sent or received; for a `CANCEL`, the `CANCEL`'s code, even in `REQ` where there is no one to send it to; and 0 otherwise.

### D-F1-2 · Packets a state does not expect, and precondition failures

A well-formed packet from the bound peer that no row above names is ignored: no action, no timer change.  That covers an OACK after negotiation, a request, a handshake packet, an ACK at a receiver, and a DATA at a sender.  Ignoring rather than aborting means a reflected or replayed packet costs nothing, which matters once F4 lets correctly tagged packets through in both directions (D-F4-3).

A malformed datagram from the bound peer ends the transfer with ERROR 4, as RFC 1350 has most errors do.  In an authenticated transfer such a datagram never reaches F1: F4 drops it (PQT-REQ-403).

An event that cannot happen in the current state is a precondition failure, and the step returns `PQT_E_STATE` with no actions and no change: `DATA_READY` outside `FETCH(n)` or for a block other than `n`; `SOURCE_ERROR` outside `FETCH`; `SINK_ERROR` outside `RECV` and `DALLY`.  `DATA_READY` carrying more octets than the agreed blksize returns `PQT_E_INVALID_ARGUMENT`.  `SOURCE_ERROR`, `SINK_ERROR`, and `CANCEL` carry a code from 0 to 8, the codes an ERROR can carry (D-F2-4); any other code returns `PQT_E_INVALID_ARGUMENT`.  The state is checked before the argument, so an event that fails both returns `PQT_E_STATE`.

A `TIMER` event is acted on only if a timer is armed and the event's generation is the one the latest `SET_TIMER` carried.  Any other `TIMER` event is ignored, with status `PQT_OK`.

In `ENDED`, every call returns `PQT_E_STATE`, a `TIMER` event and `pqt_tid_check` included, so no ERROR 5 is sent on behalf of a finished transfer.

### D-F1-3 · Timers and retransmission

The machine has one timer.  Every `SET_TIMER` carries a generation, one greater than the last; the first is 1.  `SET_TIMER` replaces any armed timer.  `CANCEL_TIMER` disarms it.

The retransmission timeout `rto`, in milliseconds, adapts to round trips by RFC 6298's estimator in integer arithmetic:

- At start, `rto` is `rto_initial_ms`.  When a `timeout` option is agreed, `rto` becomes `clamp(timeout_s × 1000, rto_min_ms, rto_max_ms)` at the moment of agreement: at start for a responder, and on accepting the OACK for an initiator, after any sample that OACK yields.  `srtt` and `rttvar` are kept, so later samples adapt `rto` as usual.  A profile that selects TimeoutOption sets `rto_max_ms` to at least `timeout_max_s × 1000`, so that the clamp never changes an agreed value.
- A **sample** is taken when a packet arrives that answers the outstanding packet, if that packet was sent exactly once (Karn's rule): `R = now_ms − sent_ms`, modulo 2³².  For the sender, ACK `n` answers DATA `n`, and ACK 0 answers the OACK.  For the receiver, DATA `n` answers ACK `n − 1` or the OACK.  For the initiator, the first reply answers the request.
- On the first sample: `srtt = R`, `rttvar = R div 2`.  On each later one: `rttvar = (3 × rttvar + |srtt − R|) div 4`, then `srtt = (7 × srtt + R) div 8`.  After either: `rto = clamp(srtt + max(1, 4 × rttvar), rto_min_ms, rto_max_ms)`.
- On a timeout with retransmissions left: `rto = min(2 × rto, rto_max_ms)`, then the last packet is resent and `SET_TIMER(rto)`.  The resent packet is marked as sent more than once, so its answer yields no sample.
- A new packet is sent with the current `rto`, which stays backed off until a sample replaces it.
- `sent_ms` is the `now_ms` of the event in whose step the packet was first sent.

The retransmission count is per packet.  It is 0 when a packet is first sent and increases by one per resend on a timeout; when a timeout finds it equal to `retransmit_max`, retransmissions are exhausted.  So a packet is sent at most `retransmit_max + 1` times because of timeouts.

Resending an ACK because a DATA arrived again (in `RECV` or `DALLY`) is an answer to the peer, not a retransmission: it does not change the count, and it does not mark the ACK as sent more than once.  A sample taken later from that ACK's first sending can only overestimate the round trip, which errs toward a longer timeout.

The dally timer is `SET_TIMER(dally_ms)`, armed once, and not adapted or backed off.

**Arithmetic.**  `rto`, `srtt`, `rttvar`, `R`, and every configured time are unsigned 32-bit values.  Every expression above is evaluated exactly, in at least 64 bits, and its result is clamped as written before it is stored: `2 × rto` and `4 × rttvar` never wrap, and checked arithmetic never traps.  The clamps keep every stored value below 2³², since `rto_max_ms` is.  `pqt_xfer_start_initiator` and `pqt_xfer_start_responder` require `1 ≤ rto_min_ms ≤ rto_initial_ms ≤ rto_max_ms`, and return `PQT_E_INVALID_ARGUMENT` otherwise.

### D-F1-4 · Request decision order

`pqt_request_decide` applies these checks in order.  The first that fails decides the ERROR.

| # | Check | On failure |
|---|---|---|
| 1 | the packet is an RRQ or WRQ | `PQT_E_INVALID_ARGUMENT` (not a decision) |
| 2 | a WRQ only in a build with the Write feature | REFUSE 4 |
| 3 | the mode is `octet`, ignoring case | REFUSE 4 |
| 4 | if the resource is protected: the build has the PQ feature, `pqsid` and `pqnonce` are present and well formed (D-F1-7), and the session is live | REFUSE 2 |
| 5 | the name resolves inside the served root | REFUSE 2 |
| 6 | RRQ: the file exists.  WRQ: it does not | REFUSE 1 (RRQ), REFUSE 6 (WRQ) |
| 7 | WRQ with an accepted `tsize`: it is at most the build's PQT-PAR-03 and at most the space available | REFUSE 3 |
| 8 | RRQ: the file's size is at most `min(PQT-PAR-03, 65535 × agreed blksize − 1)` | REFUSE 3 |
| 9 | none failed | PROCEED |

Check 4 precedes checks 5 and 6 so that a requester without a session learns nothing about which protected names exist (PQT-REQ-310).  For that to hold, whether a resource is protected is server configuration decided from the requested name alone, before the name is resolved or looked up: the driver sets `facts.resource_protected` for a name that does not exist as readily as for one that does.

The server driver sets `facts.session_valid` to 1 only when the request's `pqsid` is well formed and names a live session; check 4 also checks the form itself, so a driver that gets this wrong cannot widen access.  A build's PQ_REQUIRED feature does not enter the decision: it governs an initiator (D-F1-6).  A server serves a resource only over authenticated transfers by reporting it protected.

A WRQ without a `tsize` is not checked against the space available here; if the space runs out during the transfer, the driver reports `SINK_ERROR(3)`.

On REFUSE, `send_oack` is 0 and `agreed` is all zero.  On PROCEED with `pq` 0, `session_id` and `xfer_nonce` are zero.

Options are negotiated between checks 6 and 7, by D-F1-7, so that checks 7 and 8 see the agreed values.

### D-F1-5 · Which ERROR code, when

| Situation | Code | Sent to |
|---|---|---|
| a request that fails to decode, at port 69 | 4 | the request's source |
| WRQ without the Write feature; a mode other than `octet` | 4 | the request's source |
| a malformed datagram from the bound peer, in a base transfer | 4 | the peer |
| a protected resource without a live session | 2 | the request's source |
| a name outside the served root | 2 | the request's source |
| an RRQ for a missing file | 1 | the request's source |
| a WRQ for an existing file | 6 | the request's source |
| a size beyond a ceiling, before or during the transfer; a failure to store | 3 | the request's source, or the peer |
| a failure to read the file | the driver's code: 1, 2, or 0 | the peer |
| an OACK the initiator refuses; a downgrade | 8 | the peer |
| a datagram from a TID that is not the peer's, malformed or not | 5 | that datagram's source |
| retransmissions exhausted | 0 | the peer, if bound |
| F4's failure limit reached | 2 | the peer |

A broadcast request, a malformed datagram from the server's address before binding, and any packet F4 drops get no ERROR at all.  Code 7 is never sent, since no mode that could need it is served.

### D-F1-6 · The initiator's OACK check

`pqt_oack_check` judges an OACK against the request the machine sent.  "Read" and "write" below mean the request's opcode, RRQ or WRQ.  A **decimal** is as D-F1-7 defines it.  It rejects if any of these holds:

- the request is outside the initiator's domain (below);
- the OACK names an option the request did not name;
- `blksize` is not a decimal, is below 8, or is above the requested value, compared as numbers;
- `timeout` differs, octet for octet, from the requested value;
- `tsize` is not a decimal; or, on a read, exceeds `cfg.tsize_max` or `65535 × agreed blksize − 1`, compared as numbers; or, on a write, differs, octet for octet, from the requested value;
- `pqsid` or `pqnonce` differs, octet for octet, from the requested value;
- the OACK names exactly one of `pqsid` and `pqnonce`;
- `cfg.pq_required` is 1 and the OACK does not name both.

**The initiator's domain.**  A request is in it when all of these hold:

1. `cfg.role` is INITIATOR, and the opcode is RRQ when `cfg.direction` is READ and WRQ when it is WRITE;
2. `pqt_encode` accepts it (D-F2-4): no option name twice, ignoring case; at most 16 options; at most 512 octets; and the rest of that list;
3. its mode is `octet`, ignoring case;
4. it names no option but `blksize`, `timeout`, `tsize`, `pqsid`, and `pqnonce`, ignoring case;
5. `blksize`, where named, is a decimal without a leading zero, from 8 to `cfg.blksize_max`;
6. `timeout`, where named, is a decimal without a leading zero, from 1 to 255;
7. `tsize`, where named, is `0` on a read, and on a write a decimal without a leading zero no greater than `cfg.tsize_max`;
8. `pqsid` and `pqnonce` are named together or not at all, in the forms D-F1-7 gives, and both are named when `cfg.pq_required` is 1.

Three **build conditions** concern the build F1's own `info` reports.  The request names at most `max_options` options (PQT-PAR-05): F2 in the same build decodes no more, and neither does a peer built alike, whereas `pqt_encode` checks only the most permissive limit, 16.  Every option the request names belongs to a feature the build has (BlockSize, TimeoutOption, TransferSize, and PQ for `pqsid` and `pqnonce`), and so does a WRITE direction (Write).  And `cfg.pq_required` equals the build's PQRequired bit (PQT-REQ-235).

`pqt_xfer_start_initiator` refuses a request outside the domain, or a call that fails a build condition, with `PQT_E_INVALID_ARGUMENT`.  It then emits nothing, and the machine is not started.  `pqt_oack_check` rejects against a request outside the domain, whatever the OACK names.  It does not apply the build conditions: a running machine holds no request that fails them, and, called on its own, the check judges the request it is given.

The domain closes negotiation in four ways.  Every request the machine sends can be encoded.  Every option an OACK may name is one F1 can hold in `agreed`.  Every requested value is one the responder can echo exactly (D-F1-7).  And the PQ verdict depends only on the OACK and the device's policy, never on the shape of a request: with `pq_required` 1, an OACK is accepted only if it names both PQ options with the values the device chose (PQT-REQ-309).

Otherwise it accepts, and `agreed` takes each value the OACK names, the default for each it does not, and `accepted` records which were named.

On the device, `cfg.tsize_max` is the smaller of PQT-PAR-03 and the slot capacity, which is how PQT-SC-234.3 is met.

### D-F1-7 · Option values and the OACK

| Option | Value syntax | Responder accepts when | Agreed value |
|---|---|---|---|
| `blksize` | decimal | the build has BlockSize; 8 ≤ v ≤ 65464 | `min(v, PQT-PAR-01)` |
| `timeout` | decimal | the build has TimeoutOption; v inside PQT-PAR-02; no leading zero | `v` |
| `tsize` | decimal | the build has TransferSize; on an RRQ, v is 0; on a WRQ, no leading zero | RRQ: the file's size.  WRQ: `v` |
| `pqsid` | 16 lowercase hex digits | the build has PQ; both PQ options well formed; the session is live | the 8 octets |
| `pqnonce` | 32 lowercase hex digits | as `pqsid` | the 16 octets |

A **decimal** is 1 to 10 ASCII digits whose value is below 2³².  Any other value, or an option this table does not name, is omitted from the OACK.  The PQ options are accepted together or omitted together.

The responder's OACK names exactly the accepted options, lowercase, in the order of the table, with decimal values written without leading zeros and PQ values echoed as received.  It is built from `agreed` alone.  RFC 2349 has the OACK's `timeout`, and a WRQ's `tsize`, match the request's, so those two are accepted only when written without a leading zero: then the value written back is the value received, octet for octet.  A `timeout` of `01` is omitted, as any other value the responder declines.

### D-F1-8 · Ceilings during a transfer

Checked by the sender before it sends DATA `n`, and by the receiver before it delivers DATA `n`:

- **Block ceiling.**  If `n` is 65535 and the payload is a full blksize, the transfer would need block 65536.  ERROR 3 (PQT-REQ-211).
- **Size ceiling.**  If the octets sent or delivered so far, plus this payload, exceed the machine's `cfg.tsize_max`, ERROR 3 (PQT-REQ-234).  A server driver sets `cfg.tsize_max` to PQT-PAR-03; a device driver sets it to the smaller of PQT-PAR-03 and its slot capacity.

The agreed `tsize` is not a ceiling.  It is what the peer said the size would be: a device uses it to refuse an image too large for its slot before any data flows (D-F1-6) and to tell its update agent what is coming.  A receiver enforces its own ceiling and nothing the peer stated (PQT-REQ-234).

A payload of exactly the agreed blksize in block 65535 is the case the ceiling exists for.  A shorter one is the final block and is fine.

---

## F3: PQ handshake

### D-F3-1 · Message flow

```
device (initiator)                                 server (responder, port 69)
  N  <- 32 fresh octets
  E  <- 32 fresh octets
  (ct, ss) = KEM.Encaps(pkS, E)
  KEMINIT(N, ct)  ------------------------------->   ss = KEM.Decaps(skS, ct)
                                                    derive th, sid, Ks, confirm
                                                    store sid -> Ks
                  <-------------------------------  KEMREPLY(sid, confirm)
  check sid, confirm; ESTABLISHED(sid)
  X  <- 16 fresh octets
  RRQ(file, "octet", blksize, tsize 0,
      pqsid hex(sid), pqnonce hex(X))  ---------->   request decision; Kx, Kdata, Kack
                  <-------------------------------  OACK(..., pqsid, pqnonce)    [new TID]
  OACK check; NEGOTIATED; Kx, Kdata, Kack
  AACK 0          ------------------------------->
                  <-------------------------------  ADATA 1
  AACK 1          ------------------------------->
  ...
```

The handshake runs between the device's port and the server's port 69; it has no TIDs of its own.  The device's handshake machine accepts a KEMREPLY or ERROR only from the server's endpoint, its address and port 69, and ignores packets from anywhere else, the server's address at another port included.

**The initiator's steps.**

| State | Event | Actions | Next |
|---|---|---|---|
| start | | `SEND(KEMINIT)`, `SET_TIMER(rto)` | `WAIT` |
| `WAIT` | KEMREPLY with the right `sid` and a valid `confirm` | `CANCEL_TIMER`, `ESTABLISHED(sid)` | `UP` |
| `WAIT` | KEMREPLY that fails either check, failures below `auth_failure_max` | none | `WAIT` |
| `WAIT` | KEMREPLY that fails, reaching `auth_failure_max` | `CANCEL_TIMER`, `FAILED(aborted, 0)` | `DOWN` |
| `WAIT` | ERROR | `CANCEL_TIMER`, `FAILED(aborted, code)` | `DOWN` |
| `WAIT` | the armed timer, retransmissions left | `SEND(KEMINIT)`, identical octets, `SET_TIMER(rto)` after backoff | `WAIT` |
| `WAIT` | the armed timer, exhausted | `CANCEL_TIMER`, `FAILED(abandoned, 0)` | `DOWN` |
| `WAIT` | `CANCEL` | `CANCEL_TIMER`, `FAILED(aborted, 0)` | `DOWN` |
| `WAIT` | anything else | none | `WAIT` |

A KEMREPLY **fails** when its `sid` differs from the device's own `th[0..8)` or its `confirm` does not verify under `Kc`.  Only a KEMREPLY that fails counts toward `auth_failure_max`.  A datagram that does not decode is `MALFORMED`, falls under "anything else", and does not count, unlike in F4 (D-F4-2).

`CANCEL` ignores the event's `error_code`: the handshake sends no ERROR, and ends `FAILED(aborted, 0)`.  `UP` and `DOWN` are terminal.  Every step there is `PQT_E_STATE`, as in F1's `ENDED`, and the driver stops routing datagrams to the machine.  `pqt_hs_transfer_keys` before `UP` is `PQT_E_STATE`.

Timer generations and backoff follow D-F1-3, without samples: the handshake's `rto` starts at `rto_initial_ms` and only doubles, with D-F1-3's arithmetic.  `pqt_hs_start` requires `1 ≤ rto_initial_ms ≤ rto_max_ms`.

### D-F3-2 · Key schedule

```
th      = H("PQT-v1 transcript" ‖ H(pkS) ‖ N ‖ ct)
sid     = th[0..8)
Ks      = KDF(ss, "PQT-v1 session", th)
Kc      = KDF(Ks, "PQT-v1 confirm", ε)
confirm = MAC(Kc, sid)
```

`pkS` is the server's KEM public key, the one the device holds as a trust anchor.  `ε` is the empty context.

The transcript hash binds the server's identity, the device's fresh nonce, and the ciphertext, so the session key and the session id are both functions of the whole exchange (PQT-REQ-303, PQT-REQ-305).  Only a holder of `skS` can compute `ss`, so only it can compute `confirm`: that is how the server is authenticated.  Nothing in the exchange identifies the device (PQT-REQ-312).

### D-F3-3 · Keys for one transfer

```
B      = be16(opcode) ‖ LP(filename) ‖ LP(lower(mode)) ‖ be16(k)
         ‖ for each requested option, sorted by lower(name):  LP(lower(name)) ‖ LP(value)
         ‖ A
A      = be16(blksize) ‖ u8(timeout_s) ‖ u8(tsize_known) ‖ be32(tsize)
         ‖ u8(pq) ‖ u8(accepted) ‖ session_id ‖ xfer_nonce               (34 octets)
Kx     = KDF(Ks, "PQT-v1 transfer", H(B))
Kdata  = KDF(Kx, "PQT-v1 data", ε)
Kack   = KDF(Kx, "PQT-v1 ack", ε)
```

`k` is the number of options in the request, and the options are those of the request as sent (device) or as received (server), values unchanged.  `A` encodes the `pqt_agreed` record field by field, without its reserved octets.

Neither the request nor the OACK carries a tag.  They are protected by this derivation instead (PQT-REQ-308).  What is bound is the request's meaning and the agreed values, not every octet: a change in flight to the filename, the mode, an option's name or value, or the set of options, or to anything the OACK makes the initiator agree, gives the two ends different `B`, so different keys, and every tagged packet fails.  A change that alters neither, such as the case of the mode or of an option name, the order of the request's options, or leading zeros in an OACK's decimal, gives the same keys, and needs no protection, since neither end acts differently because of it.  The device chooses a fresh `xfer_nonce` for every request it sends, so no two of its transfers share keys, and a tagged block from one cannot be replayed into another.  The server contributes nothing fresh.  A recorded request replayed to it while the session lives derives the keys of the transfer that request began, and starts a transfer in which the recorded tagged packets verify again.  The device is not exposed, since it answers no request.  The server can be made to run, again, a transfer it has already run: to re-send a file, or, in a build with Write, to accept a recorded upload again over any newer copy.  This is accepted (PQT-RR-15); binding a value the server chooses, or keeping the nonces each session has used, would close it, and is the server designer's to add.

### D-F3-4 · The responder's session table

The table holds at most `table_max` entries of `(sid, Ks, created_ms)`.  An entry is **live** at time `t` if `t − created_ms < session_lifetime_ms`, modulo 2³²; its **age** at `t` is `t − created_ms` modulo 2³².  `pqt_hs_resp_init` requires `1 ≤ table_max`, since a table with no slot could neither store a session nor evict one; `1 ≤ session_lifetime_ms < 2³¹`, so that age is unambiguous for every live entry; and `refuse_when_full` equal to the RefuseWhenFull bit its own build reports (PQT-REQ-235).

Handling a KEMINIT computes `ss`, `th`, `sid`, `Ks`, and `confirm`.  Then:

- if a live entry has this `sid`, nothing changes;
- otherwise, every dead entry with this `sid` is wiped and its slot emptied; then the entry goes into the lowest-numbered empty or dead slot; failing that, every slot holds a live session, and:
  - without RefuseWhenFull, the entry replaces the live entry with the greatest age, the lowest slot winning a tie;
  - with RefuseWhenFull, the KEMINIT is **refused**: nothing is stored, nothing is sent, and the action is `PQT_HACT_NONE`;

and, unless the KEMINIT was refused, the reply is `KEMREPLY(sid, confirm)` to the KEMINIT's source.  Since everything in the reply is a function of the KEMINIT and the server's key, a retransmitted KEMINIT gets the same octets back.

Before `pqt_hs_resp_handle` returns, on every path, it wipes `ss`, the confirmation key, and every copy of `Ks` it did not store: all of them when the KEMINIT was refused or a live entry already had this `sid`, all but the stored `Ks` otherwise (PQT-REQ-311).

An entry that is replaced or evicted is wiped first.  `pqt_hs_resp_expire(now_ms, &wiped)` wipes every entry that is dead at `now_ms`, empties its slot, and reports in `wiped` how many it wiped.  It changes nothing that `lookup` or the choice of slot can see, since a dead entry and an empty slot behave alike under the rule above.  The server driver calls it at least once per `session_lifetime_ms` (07-c-api.md §8).

`pqt_hs_resp_transfer_keys` for a `sid` that is not live at `now_ms` is `PQT_E_INVALID_ARGUMENT`.

ML-KEM decapsulation does not fail on a ciphertext that was tampered with; it yields an unrelated secret.  So the responder answers every well-formed KEMINIT it does not refuse, and a tampered one produces a session nobody can use and a `confirm` the device rejects.

**Refusing is silent.**  A refused KEMINIT gets no ERROR, because its source address may be forged, and an answer to it would be one more packet sent at the flood's chosen target.  The device's own retransmission is the retry: F3's initiator resends the identical KEMINIT on its backoff (D-F3-1), and it is answered once an entry has died, or the handshake ends `FAILED(abandoned)`.  Evicting and refusing are both denial of service under a KEMINIT flood (01-conops.md PQT-TS-05), so the choice is the server designer's, as a feature (04-product-line.md RefuseWhenFull).

---

## F4: Integrity

### D-F4-1 · Where F4 sits

In an authenticated transfer (`agreed.pq` is 1), the driver keys F4 when the machine emits `NEGOTIATED` (device) or when the request decision says PROCEED (server).  From then on:

- every packet the machine emits for sending passes through `pqt_integ_wrap`, which turns DATA into ADATA and ACK into AACK, tagged as below, and passes every other packet unchanged;
- every datagram from the bound peer that decodes passes through `pqt_integ_unwrap` before F1 sees it; one that does not decode goes to `pqt_integ_note_malformed` instead.

```
ADATA tag = MAC(Kdata, be16(block) ‖ payload)
AACK tag  = MAC(Kack,  be16(block))
```

### D-F4-2 · Verdicts and the failure count

| Received | Verdict | F1 sees |
|---|---|---|
| ADATA or AACK whose tag verifies | PASS | the DATA or ACK inside |
| ADATA or AACK whose tag fails | DROP, or ABORT at the limit | nothing |
| a plain DATA or ACK | DROP, or ABORT at the limit | nothing |
| a datagram that fails to decode | DROP, or ABORT at the limit | nothing |
| ERROR, OACK, or any other opcode | PASS | the packet unchanged |

Each DROP adds one to a per-transfer failure count.  The failure that brings the count to `auth_failure_max` returns ABORT instead of DROP.  On ABORT the driver gives F1 `CANCEL(2)`, so the peer receives ERROR 2 and the transfer ends aborted (PQT-REQ-404).  The exception is a receiver in `DALLY`, whose transfer has already completed: `CANCEL(2)` there ends it completed and sends nothing (D-F1-1).  After ABORT every call returns `PQT_E_STATE`.

### D-F4-3 · What is not authenticated, and why

**ERROR is not authenticated.**  ERRORs are sent before any keys exist (every request refusal), to hosts that have none (ERROR 5 to a foreign TID), and by a peer whose keys may be the thing that went wrong.  Tagging them would need a second, unkeyed path for those cases, and would buy little.  An attacker on the path can end a transfer by dropping packets just as well.  An attacker off the path who forges source addresses and guesses the peer's port can forge an ERROR too, and that is the residual risk: a forged ERROR from the peer's TID ends a transfer aborted (01-conops.md PQT-RR-01).  It cannot make the device accept anything.

**OACK and the request are not tagged.**  They are bound into the keys instead (D-F3-3).

**DATA and ACK are tagged under different keys.**  A tagged packet reflected back at its sender is therefore an ADATA arriving at a sender or an AACK arriving at a receiver, which F1 ignores (D-F1-2), rather than a packet that verifies under the wrong role.

**The handshake's own packets** are protected by the key confirmation of D-F3-2, not by F4.

---

## F5: Firmware acceptance

### D-F5-1 · The container

As `pqt_acceptance.h` lays it out: a 68-octet header, the payload, and a 7856-octet signature.

```
header    = "PQFW" ‖ u8(1) ‖ u8(1) ‖ be16(0) ‖ device_class(16) ‖ be32(version)
            ‖ be32(security_epoch) ‖ be32(payload_len) ‖ H(payload)
signature = SIG.Sign(vendor_sk, "PQT-v1 firmware" ‖ header)
container = header ‖ payload ‖ signature
```

### D-F5-2 · Check order

`pqt_accept_finish` returns the first verdict whose condition holds:

| # | Verdict | Condition |
|---|---|---|
| 1 | `INCOMPLETE` | `transfer_completed` is 0 |
| 2 | `TOO_LARGE` | more than `image_max` octets were absorbed |
| 3 | `MALFORMED` | fewer than 68 octets; wrong magic, format, or suite; nonzero reserved octets; or total length ≠ 68 + `payload_len` + 7856 |
| 4 | `BAD_SIGNATURE` | the signature does not verify under the vendor key over `"PQT-v1 firmware" ‖ header` |
| 5 | `DIGEST_MISMATCH` | `H(payload)` differs from the header's digest |
| 6 | `WRONG_DEVICE` | the header's device class differs from the device's |
| 7 | `ROLLBACK` | the security epoch is below the device's rollback floor |
| 8 | `NOT_NEWER` | the version is not greater than the running version |
| 9 | `ACCEPT` | none of the above |

Lengths are compared exactly.  The sum 68 + `payload_len` + 7856 exceeds 2³² − 1 whenever `payload_len` is above 4,294,959,371, so an implementation computes it, and every offset it derives from `payload_len`, in arithmetic that cannot wrap: at least 64 bits wide, or checked, with an overflow counting as a mismatch.  A sum that would wrap to the container's length is no match: that container is `MALFORMED`, and no signature is looked for (PQT-SC-501.2).

`header_valid` is 1 exactly when the verdict is `DIGEST_MISMATCH` or a later one, so that checks 1 to 4 all passed.  An incomplete or oversized image reports 0 even if its header and signature are sound: a streaming F5 that has stopped absorbing no longer holds the signature to check.

The signature is checked before any claim the header makes is used: the digest, the device class, the epoch, and the version mean nothing until the vendor's signature says the vendor wrote them.  F5 streams: it keeps the header, the running hash of the payload, and the trailing octets that may turn out to be the signature, and it stops absorbing (keeping only a count) once `image_max` is passed (PQT-REQ-506).

### D-F5-3 · Verify what you boot

The device runs F5 over the octets read back from the slot after they have been written, not over the octets as they arrived.  A storage fault between transfer and boot is then caught by the same check as an attack, and the image judged is the image booted.

---

## F6: Update agent and boot selection

### D-F6-1 · The boot control record

As `pqt_update.h` lays it out: 36 octets, big-endian, two copies.  The check field is CRC-32/ISO-HDLC (reflected polynomial `0xEDB88320`, initial value and final XOR `0xFFFFFFFF`; the CRC of `"123456789"` is `0xCBF43926`) over octets 0 to 31, stored big-endian.

A copy is **valid** when its check matches and: `active_slot` is 0 or 1; `pending_slot` is 0, 1, or `0xFF`; `pending_slot` is not `active_slot`; `trials_left` is 0 when `pending_slot` is `0xFF`; each `slot_valid` is 0 or 1; every reserved octet is 0.

The **current record** is the valid copy with the greater `seq`; when both are valid with equal `seq`, copy 0.  A write goes to the other copy with `seq + 1`.

### D-F6-2 · Boot selection

`pqt_boot_select`, from the two stored copies:

1. No valid copy: boot nothing (`PQT_SLOT_NONE`, recovery).
2. A pending slot that is valid, with epoch at or above the floor, and `trials_left > 0`, in a record whose `seq` is below 2³² − 2: write the record with `trials_left − 1`, then boot the pending slot.
3. A pending slot otherwise (not valid, below the floor, out of trials, or in a record whose `seq` is 2³² − 2): write the record with the pending slot cleared and marked invalid, then continue at 4 with that record.
4. The active slot valid, with epoch at or above the floor: boot it.
5. Otherwise: recovery.

`seq` does not wrap, so nothing can be written after a record whose `seq` is 2³² − 1.  When step 3 finds such a record, the selector writes nothing, ignores the pending slot, and continues at step 4 with the record as stored.  Step 2 stops one record earlier, so that a pending slot is never booted from a record whose `seq` is 2³² − 1.  `START` reads boot selection's choice back from the record it wrote (D-F6-3), and at 2³² − 1 a record just written to boot the pending slot would look exactly like one the selector found there and passed over.  At a few writes per update none of this is reached in service; these rules make the function total, and keep it in step with `START`.

**Clearing** a pending slot sets `pending_slot` to `0xFF`, `trials_left` to 0, and that slot's `slot_valid` to 0, and leaves its version and epoch as they were.  The commit's marking the other slot invalid (D-F6-3) changes only its `slot_valid`, too.  Only the install's first write zeroes a slot's version and epoch, since the slot is about to be erased.  Step 3 writes the record even when step 5 then enters recovery: `write_first` is 1 and the slot is `PQT_SLOT_NONE`.

"Write, then boot" is `write_first = 1` with the record and the copy to write.  The decrement is persisted before the trial image runs, so an image that hangs or resets the device uses up a trial each time and cannot be tried forever (PQT-REQ-604).  A trial is therefore counted when the selector chooses it, not when the image runs.  Power lost after the decrement is written and before control passes to the image spends that trial without running the image, so the image runs at most `trial_boots` times.  Counting runs exactly would need the write and the hand-over to be one atomic step.  No storage or boot path this ICD assumes gives that, and spending a trial early errs toward the image already accepted and committed.

### D-F6-3 · The agent's sequence

The agent holds the current record and which copy holds it.  `START` sets both from the copies, and puts the agent in `TRIAL` if the booted slot is the pending slot, and in `IDLE` otherwise.  `START` with no valid copy returns `PQT_E_INVALID_ARGUMENT`: the boot selector boots nothing in that case (D-F6-2), so no agent can be running.  So does a `START` whose `booted_slot` is not the slot boot selection chose.  `START` is given the copies as they stand after boot selection's own write, and from their current record `R` the slot boot selection chose is: the pending slot, if one is set, it is valid with epoch at or above the floor, and `R.seq` is below 2³² − 1 (its `trials_left` may by now be 0); otherwise the active slot, if it is valid with epoch at or above the floor.  `booted_slot` must be that slot.  The rule reads the choice back exactly, because boot selection never boots a pending slot from a record whose `seq` is 2³² − 1 (D-F6-2).  Without the check, an agent told it booted the inactive slot would install over the only accepted image, and one told it booted the active slot while a trial was due would install over the image on trial.  "No pending slot" in the tables below means a cleared pending slot as D-F6-2 defines it, with `trials_left` 0.

**Install.**

| State | Event | Actions | Next |
|---|---|---|---|
| `IDLE` | `INSTALL_BEGIN(len)`, `len` above slot capacity | `REPORT(TOO_LARGE)` | `IDLE` |
| `IDLE` | `INSTALL_BEGIN(len)` | `WRITE_BCR`: target slot invalid, its version and epoch 0, no pending slot | `INVALIDATING` |
| `TRIAL` | `INSTALL_BEGIN` | `REPORT(BUSY_IN_TRIAL)` | `TRIAL` |
| `INVALIDATING` | `STORAGE_DONE(ok)` | `ERASE_SLOT(target)` | `ERASING` |
| `ERASING` | `STORAGE_DONE(ok)` | none | `RECEIVING` |
| `RECEIVING` | `CHUNK(offset, data)`, empty | none | `RECEIVING` |
| `RECEIVING` | `CHUNK(offset, data)`, past slot capacity | `REPORT(TOO_LARGE)` | `IDLE` |
| `RECEIVING` | `CHUNK(offset, data)` | `WRITE_SLOT(target, offset, data)` | `WRITING` |
| `WRITING` | `STORAGE_DONE(ok)` | none | `RECEIVING` |
| `RECEIVING` | `INSTALL_END(outcome)`, not completed | `REPORT(TRANSFER_FAILED)` | `IDLE` |
| `RECEIVING` | `INSTALL_END(completed)` | `READBACK(target, octets written)` | `VERIFYING` |
| `VERIFYING` | `VERDICT(accept)` | `WRITE_BCR`: target valid, its version and epoch from the header, pending = target, `trials_left` = `trial_boots` | `MARKING` |
| `VERIFYING` | `VERDICT(reject)` | `REPORT(REJECTED, reason)` | `IDLE` |
| `MARKING` | `STORAGE_DONE(ok)` | `REPORT(INSTALLED_PENDING)`, `REBOOT` | `REBOOTING` |
| `RECEIVING` | `CANCEL` | `REPORT(TRANSFER_FAILED)` | `IDLE` |
| `INVALIDATING`, `ERASING`, `WRITING`, `VERIFYING`, `MARKING` | `STORAGE_DONE(failed)` | `REPORT(STORAGE_FAILED)` | `IDLE` |
| `IDLE` | `CHUNK`, `INSTALL_END`, or `CANCEL` | none | `IDLE` |
| `TRIAL` | `CHUNK`, `INSTALL_END`, or `CANCEL` | none | `TRIAL` |

The target slot is always the one that is not active (PQT-REQ-601).  `CHUNK` offsets are contiguous from 0; any other offset is `PQT_E_INVALID_ARGUMENT`, and changes nothing.  A chunk is past slot capacity when its offset plus its length exceeds the capacity.  That sum is computed exactly: with a capacity near 2³² − 1 it can exceed 2³² − 1, and a sum that would wrap is past capacity, not a small number within it.  Since the offset never exceeds the capacity, the test `length > slot_capacity − offset` is the same test and cannot wrap.

The driver gives `INSTALL_BEGIN` the transfer's agreed `tsize`, or 0 when no size was agreed; a length of 0 is never above capacity, and the chunks are checked as they come.  An install the agent ends early (`TOO_LARGE`, `REJECTED`, `STORAGE_FAILED`) leaves it in `IDLE` while the transfer may still be running: the driver cancels the transfer, and the chunks, the `INSTALL_END`, or the `CANCEL` that still arrive are ignored by the `IDLE` row; the rest of a transfer answered with `BUSY_IN_TRIAL` is ignored by the `TRIAL` row the same way.  Every other (state, event) pair the tables do not list is `PQT_E_STATE` and changes nothing.

A failed trial is reverted by the boot selector (D-F6-2), not by the agent.  When the reverted image boots, `START` finds no pending slot and puts the agent in `IDLE`; v0.1 has no report for the revert.

**Commit.**

| State | Event | Actions | Next |
|---|---|---|---|
| `TRIAL` | `HEALTH_OK` | `WRITE_BCR`: active = pending, no pending slot, `trials_left` 0, floor = max(floor, new active's epoch), the other slot invalid if its epoch is below the new floor | `COMMITTING` |
| `COMMITTING` | `STORAGE_DONE(ok)` | `REPORT(COMMITTED)` | `IDLE` |
| `COMMITTING` | `STORAGE_DONE(failed)` | `REPORT(STORAGE_FAILED)` | `TRIAL` |
| `IDLE` | `HEALTH_OK` | none | `IDLE` |

Every `WRITE_BCR` writes the record with `seq + 1` to the copy that does not hold the current record.  `seq` does not wrap: an agent whose current record has `seq` 2³² − 1 returns `PQT_E_STATE` instead of writing, which at a few writes per update is not reached in service.  The agent's belief about the current record changes only when that write's `STORAGE_DONE(ok)` arrives.  After a failed write the old record is still current, because a torn copy fails its check.

The agent never has two storage actions outstanding.  Each is completed by one event: `ERASE_SLOT`, `WRITE_SLOT`, and `WRITE_BCR` by `STORAGE_DONE`, and `READBACK` by `VERDICT`, since the driver completes a readback by having F5 judge what it read and passing on F5's verdict.  A readback whose read fails leaves F5 nothing whole to judge, so the driver completes it with `STORAGE_DONE(failed)` instead, which ends the install as any failed storage action does; the target slot stays recorded invalid.  Any other event while an action is outstanding is `PQT_E_STATE`: a `STORAGE_DONE(ok)` in `VERIFYING` included, and so is a `STORAGE_DONE` while none is.

**Why this order survives power loss** (PQT-REQ-605).  The argument is over reachable states: those in which the agent started from a record that boot selection could have produced, with `booted_slot` the slot it chose, which `START` checks.  An install starts only in `IDLE`, which `START` enters only when the booted slot is the active slot, and a commit leaves only with the newly active slot valid; so the active slot is valid at or above the floor, and the target is the other one.  The target is marked invalid before a single octet of it is erased, and marked valid only after F5 has accepted what was read back from it.  At every point in between, the record says the target holds nothing bootable, and the active slot, which no step touches, is still valid.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
