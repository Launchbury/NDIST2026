# ICD Layer 4: Product Line

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

What may vary between builds of PQ-TFTP, and what each named build claims.  A **feature** says whether a build has a capability.  A **build parameter** says how much: the ceilings and ranges that negotiation happens inside.  A **profile** names one build: its features, its parameter values, the parts it composes, and the conformance claim it supports, including what it deliberately does not do.

Every requirement in [`03-requirements.md`](03-requirements.md) names, in its Feature field, the feature that selects it; Core means every build.  Only a named profile is a supported conformance claim.  Other selections the constraints below admit are valid products of the model, and nothing in this ICD speaks for them.

## Features

| Feature | Kind | What it adds | Standard | Parts | Feature bit |
|---|---|---|---|---|---|
| Core | mandatory | lockstep TFTP reads: the request, DATA, ACK, and ERROR; the TID check; retransmission; the dally; the three outcomes; the RFC 2347 option mechanism (OACK decoding, accept or omit, the initiator's OACK check); `octet` mode | RFC 1350; RFC 1123 §4.2; RFC 2347 | F1, F2 | none: every build has it |
| BlockSize | optional | the `blksize` option | RFC 2348 | F1 | `PQT_FEATURE_BLKSIZE` (bit 0) |
| TransferSize | optional | the `tsize` option | RFC 2349 | F1 | `PQT_FEATURE_TSIZE` (bit 1) |
| TimeoutOption | optional | the `timeout` option | RFC 2349 | F1 | `PQT_FEATURE_TIMEOUT` (bit 2) |
| PQ | optional | the PQ handshake and per-block integrity: the four PQ opcodes, the `pqsid` and `pqnonce` options, protected files, and the crypto provider | this design | F3, F4; F2's PQ opcodes; check 4 of F1's request decision | `PQT_FEATURE_PQ` (bit 3) |
| PQRequired | optional | an initiator that refuses every unauthenticated response | this design | F1 (initiator), F4 | `PQT_FEATURE_PQ_REQUIRED` (bit 4) |
| RefuseWhenFull | optional | a responder that refuses a new session at a full session table, instead of evicting the oldest | this design | F3 (responder) | `PQT_FEATURE_REFUSE_WHEN_FULL` (bit 7) |
| Write | optional | the write direction (WRQ) | RFC 1350 | F1 | `PQT_FEATURE_WRITE` (bit 5) |
| UpdateAgent | optional | the A/B update agent and boot selection, and the firmware acceptance they rely on | this design | F6, F5 | `PQT_FEATURE_UPDATE_AGENT` (bit 6) |
| Netascii | optional; selected by no profile | `netascii` mode | RFC 1350 §§1, 5; RFC 1123 §4.2.4 | F1, the driver | none |
| WindowSize | optional; outside the v0.1 C API | the `windowsize` option, and the windowed transfer machine it needs | RFC 7440 | F1, as a different machine | none |

The bits are those of [`c-api/include/pqtftp/pqt_common.h`](c-api/include/pqtftp/pqt_common.h).  A build reports the OR of its bits as `pqt_build_params.features`.  Core has no bit because no build lacks it.

**Core.**  The base protocol, and the RFC 2347 option mechanism with it.  RFC 2347 belongs to Core rather than to an option feature because it adds opcode 6 to the base wire grammar: a build that negotiates nothing must still decode an OACK, and must decline options gracefully rather than refuse optioned requests (PQT-REQ-101, PQT-REQ-231).  A build with no option feature and no PQ accepts no option, sends no OACK, and serves every request on defaults.

**PQ.**  Adds KEMINIT, KEMREPLY, ADATA, and AACK to the codec (PQT-REQ-101, PQT-REQ-110); the `pqsid` and `pqnonce` options and per-file protection to F1's request decision (D-F1-4 check 4, D-F1-7); the handshake (F3) and the integrity layer (F4); and the crypto provider they call.  A build without PQ decodes the PQ opcodes as unknown, and its responder answers a KEMINIT with ERROR 4 (D-F1-5).

**PQRequired.**  The device's defense against downgrade ([`01-conops.md`](01-conops.md) PQT-TS-02).  RFC 2347 lets a responder omit any option, so a device that merely prefers authentication can be talked out of it by anyone on the path.  PQRequired makes the initiator refuse, with ERROR 8, every OACK that does not accept `pqsid` and `pqnonce` with their requested values, and every first reply that comes without an OACK: DATA 1 to a read, ACK 0 to a write (PQT-REQ-309, D-F1-1).  F1 learns the feature through `pqt_xfer_config.pq_required`: a build that selects PQRequired sets it to 1 for every transfer it initiates, and a build that does not sets it to 0.  F1 refuses to start a transfer as initiator when the field differs from the PQRequired bit its own `info` reports, so a driver cannot select the feature apart from the build (PQT-REQ-235).  The feature means nothing at a responder.  The server's counterpart is per-file protection (PQT-REQ-310), which is a fact about each file that the server's driver supplies, not a feature.

**RefuseWhenFull.**  What a responder does with a new session when every slot of its session table holds a live one.  Without the feature it evicts the oldest; with it, it refuses the KEMINIT, storing nothing and sending nothing (PQT-REQ-307, D-F3-4).  Under a KEMINIT flood both are denial of service ([`01-conops.md`](01-conops.md) PQT-TS-05): eviction lets the flood push out sessions that devices are about to use, and refusal lets it lock out every new handshake while keeping the sessions already made.  Which to prefer is the server designer's choice, so it is a feature, and a question for the red team.  F3 learns it through `pqt_hs_resp_config.refuse_when_full`, as F1 learns PQRequired, and `pqt_hs_resp_init` likewise refuses a value that differs from its own build's bit.  It means nothing at an initiator.  No profile selects it: PQT-PRF-4 evicts.

**UpdateAgent.**  F6's update agent and boot selector, and F5, whose verdict on the image as read back is the agent's VERDICT event.  F5's requirements carry the UpdateAgent feature in 03-requirements.md, and F5 is composed exactly where UpdateAgent is selected.

**Write.**  Realized in v0.1 (D-F1-1 and D-F1-4 define it), and selected by no profile.  A firmware updater only reads.  On an update server, a writable path is the path that replaces images, and this design has no device authentication to limit who would use it.  A responder without Write refuses every WRQ with ERROR 4 (D-F1-4 check 2).

**TimeoutOption.**  Realized in v0.1, and selected by no profile.  RFC 2349 requires a responder to echo an accepted `timeout` exactly, which hands the first retransmission interval to the peer, while RFC 1123 §4.2.3.2 requires the timeout to adapt.  This design reconciles the two, since an accepted value is only the initial interval and adaptation and backoff continue (PQT-REQ-233, D-F1-3), but no profile needs the option, so none takes it.  Without TimeoutOption a responder omits `timeout` from its OACK, and an initiator never requests it.

**Netascii.**  RFC 1123 §4.2.4 makes `netascii` a MUST.  This design refuses it in every profile, deliberately, and every profile's conformance claim says so.  Firmware is binary.  Netascii translation rewrites line endings, which would change the octets the vendor signed, and supporting it would add a translation layer whose buffer bound must be argued on its own, for no use in a firmware updater.  The feature is in the model so that the refusal is a stated decision rather than an absence (PQT-SC-103.3).  It has no feature bit and no realization in the v0.1 C API: F1's request decision refuses every mode but `octet` (D-F1-4 check 3).

**WindowSize.**  RFC 7440 lets an endpoint send several blocks before an ACK.  That breaks the lockstep invariant (PQT-REQ-210): one expected block number no longer tells new packets from duplicates, and the buffer an endpoint must hold becomes `blksize × windowsize`.  Selecting WindowSize therefore compiles a different state machine, not the lockstep one with a parameter changed, and every argument that rests on lockstep must be restated for it, the PQ layer's conservative extension (PQT-REQ-405) among them.  It is outside the v0.1 C API: it has no feature bit, `pqt_build_params` has no field for its ceiling, and no event or action describes a window.  PQT-PAR-04 is registered below so that its ceiling is argued once, before anyone builds it.

## Constraints

1. **Core is selected in every build.**  It is the protocol.
2. **PQRequired requires PQ.**  Only a build that can authenticate can refuse everything unauthenticated.
3. **UpdateAgent requires PQ.**  F5 verifies the vendor's signature through the crypto provider, against a trust anchor, and only a PQ build has either (PQT-REQ-301, PQT-REQ-502).  An A/B agent that installed unsigned images would keep a device bootable through every power loss, and bootable with whatever arrived.
4. **Netascii and WindowSize are not selected in v0.1.**  Neither has a realization in the v0.1 C API.
5. **WindowSize may be selected with PQ only once PQT-REQ-405 is restated over the windowed machine.**  The integrity layer's argument is stated over the lockstep machine, and nothing yet restates it.
6. **RefuseWhenFull requires PQ.**  Only a PQ build has a session table to be full.

**Role is not a feature.**  The same features describe a device and a server: PQT-PRF-1 and PQT-PRF-3 report the same `features` word.  Which parts a build composes depends on its role as well as its features.  A device composes F1 as initiator and, with PQ, F3's initiator.  A server composes F1 as responder, with the request decision, and, with PQ, F3's responder and its session table.  Only a device composes F5 and F6.

## Build parameters

Build parameters are constants of a build (PQT-REQ-235).  They are fixed when the build is made, and no configuration file, environment variable, argument, or protocol exchange changes them.  A build parameter is not a negotiated value.  It is the envelope negotiation happens inside: a peer may ask for `blksize 65464` and get 1428, but nothing a peer or an operator does at run time can make a build agree to more than 1428.

Every component reports the parameters it was built with, in the `params` field of the record its `pqt_<part>_info` function returns.  Before a composition runs, its driver compares the records of all its components, and refuses to start on any difference ([`07-c-api.md`](07-c-api.md) §7; PQT-SC-235.1).  The comparison covers every field of `pqt_build_params` but `api_version`, `features` included, and requires the same MAJOR version in `api_version`, so that parts at versions 0.1.0 and 0.1.3 compose and parts at 0.1.0 and 1.0.0 do not.

Several parts also take a parameter's value in a configuration record or an argument: `pqt_xfer_config.retransmit_max`, `blksize_max`, and `tsize_max`; `pqt_hs_config.retransmit_max` and `auth_failure_max`; `pqt_hs_resp_config.table_max`; the `auth_failure_max` argument of `pqt_integ_init`; and `pqt_codec_limits.max_options`.  That is how the value reaches a part written in another language, not a second place to choose it.  A driver passes the build's value, or, where the design says so, a tighter one: on the device, `tsize_max` is the smaller of PQT-PAR-03 and the slot's capacity (D-F1-6).

| Id | Parameter | `pqt_build_params` field | Feature | RFC range | Binding | Reference value |
|---|---|---|---|---|---|---|
| PQT-PAR-01 | agreed block size | `blksize_max` | BlockSize | 8 to 65464 octets (RFC 2348) | ceiling | 1428 |
| PQT-PAR-02 | accepted `timeout` | `timeout_min_s`, `timeout_max_s` | TimeoutOption | 1 to 255 seconds (RFC 2349) | range | 1 to 60 seconds |
| PQT-PAR-03 | transfer size | `tsize_max` | Core for the ceiling; TransferSize for the option | 0 upward; RFC 2349 states no maximum | ceiling | 67,108,864 octets (64 MiB) |
| PQT-PAR-04 | window size | none in v0.1 | WindowSize | 1 to 65535 (RFC 7440) | ceiling | 16 |
| PQT-PAR-05 | option pairs per request | `max_options` | Core | none stated; RFC 2347 bounds the request at 512 octets | ceiling | 16 |
| PQT-PAR-06 | retransmissions per packet (`retransmit_max`) | `retransmit_max` | Core | none; RFC 1350 bounds nothing, and RFC 1123 §4.2.3.2 requires backoff but no count | ceiling | 5 |
| PQT-PAR-07 | tolerated authentication failures (`auth_failure_max`) | `auth_failure_max` | PQ | none; the PQ layer is this design's | ceiling | 8 |
| PQT-PAR-08 | responder session table (`session_table_max`) | `session_table_max` | PQ | none; the PQ layer is this design's | ceiling | 64 |

**Binding.**  A **ceiling** is a bound the build never exceeds: a request above it is clamped down to it (`blksize`) or refused (the rest).  A **range** is a set of admissible values, used where a request outside it can only be declined, never clamped: `timeout`, which RFC 2349 requires a responder to echo exactly.

**Reference value.**  The value the argument below lands on.  Every profile in this document binds every parameter at its reference value.  A parameter whose feature a build does not select is still reported, because `pqt_build_params` has a field for it, at its reference value, and governs nothing in that build.  Values are in octets and seconds throughout.

### PQT-PAR-01 · Block size ceiling: 1428

**RFC range.**  8 to 65464 octets (RFC 2348).  **Binding.**  Ceiling: a responder answers a larger request with 1428 (PQT-REQ-232).

The largest UDP payload that crosses a 1500-octet Ethernet link without IP fragmentation is 1472 octets over IPv4 (1500 − 20 − 8) and 1452 over IPv6 (1500 − 40 − 8).  A DATA packet carrying 1428 octets is 1432 octets long, which fits either, with 20 octets to spare over IPv6 for a small encapsulation.  Fragmentation matters because a block is lost whole if any one of its fragments is lost, and the transfer then waits out a retransmission.

**The PQ tag changes the arithmetic.**  An ADATA adds a 32-octet tag, so a full ADATA at 1428 is 1464 octets.  That still fits over IPv4, with 8 octets to spare, but exceeds the IPv6 limit by 12.  A PQ device on an IPv6 link with a 1500-octet MTU avoids fragmentation by requesting a `blksize` of 1416 or less (1416 + 36 = 1452), and the server's ceiling does not stand in its way, since a responder accepts any request at or below its ceiling.  This document keeps 1428 as the ceiling in every profile.  A ceiling is the most a responder agrees to, not what an initiator must ask for, and the margin a link needs is a fact about the link, not about the build: binding 1416 in the PQ profiles would cost every IPv4 deployment 12 octets a block, and would give the PQ profiles a build record that differs from the base ones for no reason the build can know.  The criteria of 03-requirements.md are stated at 1428 (PQT-SC-232.2, PQT-SC-407.1).

The ceiling also sizes F1's state when the build is made (`pqt_xfer_state_size(blksize_max)`), which is what makes the receive buffer a constant of the build rather than a quantity two peers negotiate (PQT-REQ-904).

### PQT-PAR-02 · Timeout range: 1 to 60 seconds

**RFC range.**  1 to 255 seconds (RFC 2349).  **Binding.**  Range.

The one parameter that cannot be a ceiling.  RFC 2349 requires an accepted `timeout` to be echoed exactly, so a responder asked for 200 cannot answer 60; it can only accept the value or omit the option (PQT-REQ-233).  The build's bound therefore decides which requests are answerable, not what the answer is, and a request outside it is answered by omitting the option.  An implementation that clamps here, by analogy with `blksize`, is wrong.

The lower end is the RFC's.  The upper end is a judgment, not anything RFC 2349 says: a peer that asks for a retransmission interval longer than a minute is misconfigured, or is holding a transfer open cheaply.  No profile selects TimeoutOption, so in every profile this parameter is reported and governs nothing.

### PQT-PAR-03 · Transfer size ceiling: 67,108,864 octets

**RFC range.**  0 upward; RFC 2349 states no maximum.  **Binding.**  Ceiling.  A WRQ stating a larger `tsize` is refused with ERROR 3 before any data (PQT-REQ-234).  An RRQ for a larger file is refused with ERROR 3 (D-F1-4 check 8).  An OACK stating a larger size is refused with ERROR 8 (D-F1-6).  A transfer that grows past it is ended with ERROR 3 (D-F1-8).

RFC 2349 says nothing about how large `tsize` may be, and that silence is why a build needs a ceiling.  `tsize` is the peer's claim.  The ceiling is the receiver's own limit, enforced whatever the peer stated, and it is stronger than the claim only because no runtime input can raise it (PQT-REQ-234, PQT-REQ-235).  Although the `tsize` option belongs to TransferSize, the ceiling governs every build: the request decision and the size check during a transfer apply it whether or not the option was negotiated (D-F1-4, D-F1-8).

64 MiB admits an unusually large firmware image without admitting an arbitrary transfer.  A 64 MiB container carries at most 67,100,940 octets of payload, after its 68-octet header and 7,856-octet signature.  Because block numbers do not wrap, a transfer is also limited to 65535 × blksize − 1 octets (PQT-REQ-211): 33,553,919 at the default block size of 512, below this ceiling, and 93,583,979 at 1428, above it.  A transfer at the default block size is therefore limited by the block count, and one at 1428 by this parameter.  On a device the effective limit is the smaller of this ceiling and the slot's capacity (D-F1-6).

### PQT-PAR-04 · Window size ceiling: 16

**RFC range.**  1 to 65535 (RFC 7440).  **Binding.**  Ceiling.  **Feature.**  WindowSize only.  Not a field of `pqt_build_params` in v0.1, and bound by no profile.

RFC 7440 §5 reports transfer times that fall steeply as the window grows to 16 and improve little beyond it, while the buffer an endpoint holds grows linearly with the window: `blksize × windowsize`, 22,848 octets at 1428 × 16.  Without a ceiling, two conforming peers could agree RFC 2348's largest block with RFC 7440's largest window, about 4 GiB of buffer for one transfer.  The ceiling bounds the negotiated window.  It does not make the windowed machine a parameterization of the lockstep one.

### PQT-PAR-05 · Option pairs per request: 16

**RFC range.**  None stated; RFC 2347 bounds only the request's length, at 512 octets.  **Binding.**  Ceiling: a request with more pairs fails to decode, and is refused with ERROR 4 (PQT-REQ-109).

A request that names more options than the build allows is refused, not decoded with the excess ignored, because the option ignored could be `pqsid` (PQT-REQ-109).  The device's own request names four options (`blksize`, `tsize`, `pqsid`, `pqnonce`), and this design knows five.  Sixteen leaves room for a peer that also proposes options this design does not know, which are omitted from the OACK, without letting a request carry a list long enough to matter.  Sixteen is also the most the v0.1 C API can carry: `PQT_OPTIONS_CAP` fixes the size of `pqt_packet.options`, so a build may bind less, but not more.  A build that binds less, below the device's four, binds its own initiator too: F1 refuses to start a request naming more options than its build's `max_options`, since a peer built alike could not decode it (D-F1-6).

### PQT-PAR-06 · Retransmissions per packet: 5

**RFC range.**  None.  RFC 1350 permits retransmission forever; RFC 1123 §4.2.3.2 requires an adaptive timeout with exponential backoff, but no count.  **Binding.**  Ceiling.

After this many retransmissions of one packet without progress, an endpoint ends the transfer abandoned (PQT-REQ-208); the handshake applies the same bound to KEMINIT (PQT-REQ-306).  A packet is therefore sent at most six times.  Because the timeout doubles at each retransmission, an endpoint gives up 63 times the timeout it first sent the packet with, less where the configured maximum clamps: for a request sent with an initial timeout of 1 s and a maximum of 8 s, the configuration of PQT-TR-F1-001, about 31 s.  That rides out a burst of loss on a poor link, and still notices a dead peer in well under a minute.  The count bound is this design's, and nothing in the design depends on its being small (PQT-SC-208.3).

### PQT-PAR-07 · Tolerated authentication failures: 8

**RFC range.**  None; the PQ layer is this design's.  **Binding.**  Ceiling.

Two counts use it.  F4 counts the packets it drops in one transfer (failed tags, plain DATA or ACK, and datagrams that fail to decode) and returns ABORT at the eighth, which ends the transfer with ERROR 2 (PQT-REQ-404).  F3's initiator counts KEMREPLYs that fail its checks, and ends the handshake at the eighth (PQT-REQ-304).

Honest traffic produces almost no failures: a correctly tagged duplicate still verifies, and a datagram from another TID never reaches F4.  What is left is the occasional datagram damaged in a way the UDP checksum missed, and over IPv4 that checksum is optional.  Eight tolerates that, and lets a genuine reply that arrives after a forged one still succeed (PQT-SC-304.2), while a sustained stream of forgeries ends the transfer visibly instead of letting it run on.  Ending it costs nothing an attacker could not already take with one forged ERROR (01-conops.md PQT-RR-01, PQT-RR-03).

At the reference values, a key mismatch alone does not reach this limit.  If the request or the OACK of a read is altered in flight (PQT-REQ-308), the server waits for an ACK 0 it can never verify, and the device resends its AACK 0 at most six times (PQT-PAR-06).  The server sees at most six failures, and the transfer ends by retransmission exhaustion.  The limit is reached only when someone adds packets of their own.

### PQT-PAR-08 · Responder session table: 64

**RFC range.**  None; the PQ layer is this design's.  The API admits 1 to 65 535 (`pqt_hs_resp_init`).  **Binding.**  Ceiling.  Used only by a server.

The server holds at most this many live sessions, and a new session arriving at a table full of live ones evicts the oldest, or, with RefuseWhenFull, is refused (PQT-REQ-307).  An entry is a session id, a session key, and a creation time, 44 octets of content, so the table's memory is small and fixed when the build is made (`pqt_hs_resp_state_size(table_max)`).  The number to size it by is how many devices may complete a handshake within one session lifetime.  It is also what a KEMINIT flood exhausts (01-conops.md PQT-TS-05): a larger table makes eviction take more KEMINITs, and bounds the server's memory, not its computation.  Sixty-four is a judgment, sized for a workshop server and a modest fleet.  A server for a large fleet would bind more, and say so in its profile.

### Values that are configuration, not build parameters

| Value | Carried in | Set by |
|---|---|---|
| initial, minimum, and maximum retransmission timeout; dally interval | `pqt_xfer_config`, `pqt_hs_config` | the driver |
| session lifetime | `pqt_hs_resp_config` | the server's driver |
| slot capacity; trial boots granted to a newly pending image | `pqt_update_config` | the device's driver |
| device class; largest image judged | `pqt_device_state` | provisioning |
| running version; rollback floor | `pqt_device_state` | the device's boot control record |
| whether a file is protected | `pqt_request_facts` | the server's driver, for each file |

The ICD fixes no value for any of these.  Each trace states the values it runs under, and a deployment chooses its own.  They are not reported by any `info` function, and a composition does not compare them.  `pqt_xfer_config.pq_required` is not among them: it is how F1 learns the PQRequired feature.

## Profiles

Each profile states what it **selects**, the `features` word it reports, what it **binds**, its **role and parts**, its **intended use**, and its **conformance claim**.  The conformance claim is the sentence a deployment will quote, so it names what the profile implements and, as plainly, what it deliberately does not.

Every profile reports this `pqt_build_params` record.  A value marked * is reported and governs nothing in that build, because its feature is not selected.

| Field | PQT-PRF-1 Base device | PQT-PRF-2 PQ device | PQT-PRF-3 Base server | PQT-PRF-4 PQ server |
|---|---|---|---|---|
| `api_version` | `0x00000100` (0.1.0) | `0x00000100` | `0x00000100` | `0x00000100` |
| `features` | `0x03` | `0x5B` | `0x03` | `0x0B` |
| `blksize_max` (PQT-PAR-01) | 1428 | 1428 | 1428 | 1428 |
| `max_options` (PQT-PAR-05) | 16 | 16 | 16 | 16 |
| `tsize_max` (PQT-PAR-03) | 67108864 | 67108864 | 67108864 | 67108864 |
| `timeout_min_s`, `timeout_max_s` (PQT-PAR-02) | 1, 60 * | 1, 60 * | 1, 60 * | 1, 60 * |
| `retransmit_max` (PQT-PAR-06) | 5 | 5 | 5 | 5 |
| `auth_failure_max` (PQT-PAR-07) | 8 * | 8 | 8 * | 8 |
| `session_table_max` (PQT-PAR-08) | 64 * | 64 * | 64 * | 64 |
| `reserved` | 0 | 0 | 0 | 0 |

The profiles differ in their features and their roles, never in their parameter values.

### PQT-PRF-1 · Base device

**Selects.**  Core, BlockSize, TransferSize.

**Features word.**  `0x03`: `PQT_FEATURE_BLKSIZE | PQT_FEATURE_TSIZE`.

**Binds.**  The reference values.  Governing in this build: PQT-PAR-01, PQT-PAR-03, PQT-PAR-05, PQT-PAR-06.

**Role and parts.**  Initiator.  F1 as initiator (transfer machine, TID check, OACK check), with `pq_required` 0; F2; the device driver.  No crypto provider, and none of F3 to F6.

**Intended use.**  The smallest composition a team can build and run, F1 and F2 alone, and the base protocol of which the PQ layer is a conservative extension (PQT-REQ-405).  It fetches a file.  It does not judge or install firmware.

**Conformance claim.**  Implements, as a TFTP client, RFC 1350 in lockstep, RFC 1123 §4.2 except as stated below, RFC 2347, RFC 2348, and the `tsize` option of RFC 2349.  Deliberate restrictions: requests `octet` mode only, and implements neither `netascii`, which RFC 1123 §4.2.4 makes a MUST, nor `mail`; never requests `timeout`, and refuses with ERROR 8 an OACK that names it; lockstep only, never requesting `windowsize`; reads only, never sending a WRQ.  Transfers at most 67,108,864 octets, and at most 65535 × agreed blksize − 1 (PQT-REQ-211).  Provides no confidentiality, no integrity, and no authentication: a file this profile fetches is not authenticated, and cannot be (01-conops.md PQT-RR-11).

### PQT-PRF-2 · PQ device

The workshop's target device: the device of every scenario in [`01-conops.md`](01-conops.md).

**Selects.**  Core, BlockSize, TransferSize, PQ, PQRequired, UpdateAgent.

**Features word.**  `0x5B`: `PQT_FEATURE_BLKSIZE | PQT_FEATURE_TSIZE | PQT_FEATURE_PQ | PQT_FEATURE_PQ_REQUIRED | PQT_FEATURE_UPDATE_AGENT`.

**Binds.**  The reference values.  Governing in this build: PQT-PAR-01, PQT-PAR-03, PQT-PAR-05, PQT-PAR-06, PQT-PAR-07.  PQT-PAR-08 governs nothing, because a device holds no session table.

**Role and parts.**  Initiator.  F1 as initiator, with `pq_required` 1 for every transfer; F2, decoding the PQ opcodes; F3's initiator; F4; F5; F6, with the update agent in the running firmware and the boot selector in the bootloader.  The crypto provider, the device driver, two firmware slots, and two copies of the boot control record.

**Intended use.**  A field device that updates its own firmware from a PQ server (PQT-PRF-4).

**Conformance claim.**  Implements, as a TFTP client, RFC 1350 in lockstep, RFC 1123 §4.2 except as stated below, RFC 2347, RFC 2348, and the `tsize` option of RFC 2349, together with this design's PQ layer.  It authenticates the update server by ML-KEM-768 key encapsulation with key confirmation; tags every DATA and ACK of a transfer; and refuses every response that does not accept its PQ options, so it never completes an unauthenticated transfer.  It installs only images the vendor signed for its device class, newer than the running image, and at or above its rollback floor; writes them only to its inactive slot; judges them as read back from storage; commits them only after a healthy trial; and keeps an accepted image bootable through a power loss at any point (PQT-REQ-605).  Deliberate restrictions, as PQT-PRF-1: `octet` only, with neither `netascii` (a MUST of RFC 1123 §4.2.4) nor `mail`; no `timeout`; lockstep only; reads only.  It does not interoperate with a server that lacks the PQ feature, by design.  It provides no confidentiality: the image crosses the network in the clear.  It does not authenticate itself to the server.  It does not protect availability: a forged ERROR or a dropped packet ends a transfer (01-conops.md PQT-RR-01, PQT-RR-02).

**Note.**  On an IPv6 link with a 1500-octet MTU, a full ADATA at 1428 fragments; such a device requests a `blksize` of 1416 or less (PQT-PAR-01).

### PQT-PRF-3 · Base server

**Selects.**  Core, BlockSize, TransferSize.

**Features word.**  `0x03`: `PQT_FEATURE_BLKSIZE | PQT_FEATURE_TSIZE`.

**Binds.**  The reference values.  Governing in this build: PQT-PAR-01, PQT-PAR-03, PQT-PAR-05, PQT-PAR-06.

**Role and parts.**  Responder.  F1 as responder (a transfer machine per transfer, the TID check, and the request decision); F2; the server driver; a file store.

**Intended use.**  A plain TFTP server, for the Base device and for exercising F1's responder side without the PQ layer.  It has no protected files.

**Conformance claim.**  Implements, as a TFTP server, RFC 1350 in lockstep, RFC 1123 §4.2 except as stated below, RFC 2347, RFC 2348, and the `tsize` option of RFC 2349.  Deliberate restrictions: serves `octet` mode only, refusing `netascii` (a MUST of RFC 1123 §4.2.4) and `mail` with ERROR 4; refuses every WRQ with ERROR 4; omits `timeout` from every OACK; lockstep only, omitting `windowsize` from every OACK.  Serves files of at most 67,108,864 octets and at most 65535 × agreed blksize − 1, refusing larger ones with ERROR 3.  Answers a KEMINIT with ERROR 4, as it does any unknown opcode.  Provides no confidentiality, no integrity, and no authentication.

### PQT-PRF-4 · PQ server

The update server of [`01-conops.md`](01-conops.md).

**Selects.**  Core, BlockSize, TransferSize, PQ.

**Features word.**  `0x0B`: `PQT_FEATURE_BLKSIZE | PQT_FEATURE_TSIZE | PQT_FEATURE_PQ`.

**Binds.**  The reference values.  Governing in this build: PQT-PAR-01, PQT-PAR-03, PQT-PAR-05, PQT-PAR-06, PQT-PAR-07, PQT-PAR-08.

**Role and parts.**  Responder.  F1 as responder (a transfer machine per transfer, the TID check, and the request decision); F2, decoding the PQ opcodes; F3's responder and its session table; F4, one instance per authenticated transfer.  The crypto provider, configured with the server's KEM secret key; the server driver; a file store in which each file is marked protected or not.

**Intended use.**  Serving signed firmware containers, as protected files, to PQ devices; and serving unprotected files to any client, Base devices included.

**Conformance claim.**  Everything PQT-PRF-3 claims, with the same deliberate restrictions, together with this design's PQ layer.  It answers every well-formed KEMINIT with a KEMREPLY that proves possession of its KEM secret key; holds at most 64 sessions, evicting the oldest, since it does not select RefuseWhenFull; serves a protected file only to a request that names a live session and carries well-formed `pqsid` and `pqnonce`, refusing every other request for it with ERROR 2 before revealing whether it exists (PQT-REQ-310); and tags every DATA and ACK of an authenticated transfer.  It does not authenticate devices, so it cannot restrict which devices fetch which files (01-conops.md, "Authentication is one-way").  It provides no confidentiality.  It does not select PQRequired, which is an initiator's feature; per-file protection does that work at a server.

## How the profiles meet

| Device | with PQT-PRF-3 Base server | with PQT-PRF-4 PQ server |
|---|---|---|
| **PQT-PRF-1 Base device** | a base transfer | a base transfer of an unprotected file; a request for a protected file is refused with ERROR 2 (PQT-REQ-310) |
| **PQT-PRF-2 PQ device** | no transfer: the server answers the KEMINIT with ERROR 4 (D-F1-5), and the device's handshake ends FAILED(aborted) (D-F3-1) | an authenticated transfer (01-conops.md PQT-OS-01) |

The failure in the lower left is the design working.  A PQ device that met a server without the PQ feature and fetched its firmware anyway would be a device that any on-path attacker could make do the same (01-conops.md PQT-TS-02).

## What the profile set does not cover

- **No profile selects TimeoutOption or Write.**  Both are realized in v0.1 and both are unexercised.  An unexercised feature is an untested conformance claim, so neither is claimed.
- **No profile selects Netascii or WindowSize.**  Neither can be selected in v0.1 (constraint 4).  The Netascii refusal is a deliberate departure from RFC 1123 §4.2.4, stated in every conformance claim above.
- **A PQ device without PQRequired** is a valid product of the model and an unsupported one.  It would accept an unauthenticated transfer whenever an attacker removed the PQ options (01-conops.md PQT-TS-02).
- **A server's fleet size** is not modeled.  PQT-PAR-08 is sized for a workshop server; a profile for a large deployment would bind more and say why.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
