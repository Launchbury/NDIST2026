# ICD Layer 1: Concept of Operations

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

What the PQ-TFTP demonstrator is for, who takes part in it, what it must do in operation, what it must withstand, and what it does not protect against.  Terms are defined in [`02-domain.md`](02-domain.md).  The obligations behind every "must hold" below are in [`03-requirements.md`](03-requirements.md), cited by identifier.

## Purpose

### The system

PQ-TFTP is a firmware updater for field devices.  A device fetches a signed firmware image from an update server over TFTP, writes it to the firmware slot it is not running from, checks what it wrote, boots it on trial, and keeps it only if it runs.  Three mechanisms protect the device, each against a different failure:

| Mechanism | Part | What it establishes |
|---|---|---|
| A post-quantum handshake: ML-KEM-768 key encapsulation to the server's provisioned public key, with key confirmation | F3 | the device is talking to the holder of the server's secret key, and each transfer has keys of its own |
| A MAC tag on every DATA and ACK of the transfer | F4 | the device acts on no block that the authenticated server did not send |
| The firmware vendor's SLH-DSA signature over the image header, which names a device class, a version, a security epoch, and the payload's hash | F5 | the image is one the vendor made, for this kind of device, newer than what runs, and not retired |

Around them, an A/B update agent and boot selector (F6) keep an accepted, bootable image in place through every power loss.

Underneath is ordinary TFTP: RFC 1350 in lockstep, as RFC 1123 §4.2 amends it, with the option negotiation of RFC 2347 and the `blksize` and `tsize` options of RFC 2348 and RFC 2349.  The PQ layer is this design's.  No RFC defines it, and its opcodes are not registered.

### The workshop

The demonstrator exists for NDIST 2026.  It is small enough to specify completely in a workshop, and it holds one example of most of the things a specifier meets in practice: a protocol state machine (F1), a parser for hostile input (F2), a key exchange (F3), a filter whose correctness is a property of composition (F4), a policy function (F5), and a storage protocol that must survive power loss (F6).

| Part | What it does | Header |
|---|---|---|
| F1 | transfer machine, TID check, request decision, OACK check | `pqt_transfer.h` |
| F2 | packet and option codec | `pqt_codec.h` |
| F3 | PQ handshake: key encapsulation, key confirmation, transfer keys | `pqt_handshake.h` |
| F4 | per-block integrity: tags on DATA and ACK, no encryption | `pqt_integrity.h` |
| F5 | firmware acceptance | `pqt_acceptance.h` |
| F6 | A/B update agent and boot selection | `pqt_update.h` |

The workshop uses the demonstrator in four steps.

1. **Specify.**  Participants write a formal specification of one or more parts, in whatever language and tool they bring.  This ICD states each part's obligations in prose, tables, and C headers, and deliberately contains no formal specification: writing one is the exercise.
2. **Build.**  Participants implement parts in any language that can export functions with the C calling convention ([`07-c-api.md`](07-c-api.md)).
3. **Compose.**  Any combination of implementations, one per part, links into a working device or server through the C ABI, because no part calls another ([`05-architecture.md`](05-architecture.md)).  The substrate (the crypto provider, the drivers, and storage) is given.  Before a composition runs, its components must report the same build parameters ([`04-product-line.md`](04-product-line.md)).
4. **Judge.**  Every specification, model, and implementation of a part is judged against one trace corpus ([`../traces/README.md`](../traces/README.md)).  A trace is one run of one part, which a conforming part either produces exactly (`accept`) or does not (`reject`).  The criteria each trace witnesses are named in 03-requirements.md.

### The ICD

| Layer | Document | Says |
|---|---|---|
| 1 | this document | why the system exists, who is involved, what it must do and withstand |
| 2 | [`02-domain.md`](02-domain.md) | the vocabulary |
| 3 | [`03-requirements.md`](03-requirements.md) | every obligation, with the criteria the traces exercise |
| 4 | [`04-product-line.md`](04-product-line.md) | features, build parameters, and the four profiles |
| 5 | [`05-architecture.md`](05-architecture.md) | components, interfaces, and the device and server compositions |
| 6 | [`06-design.md`](06-design.md) | the decisions that make each part's behavior exact |
| 7 | [`07-c-api.md`](07-c-api.md) | the rules that bind the C headers in any language |
| | [`../traces/`](../traces/) | the corpus every part is judged by |

## Actors

| Actor | Role and capabilities | Holds | Trusted for |
|---|---|---|---|
| **Device** | Initiates every exchange; fetches, installs, and boots firmware.  Runs F1 to F6, with F6's boot selector in its bootloader.  Profile PQT-PRF-2. | the two trust anchors; its device class; its running version and rollback floor, in its boot control record; two firmware slots | its own decisions: it is the party the design protects |
| **Update server** | Answers handshakes and requests at UDP port 69 and serves files.  Runs F1 as responder, F2, F3 as responder, and F4.  Profile PQT-PRF-4. | its ML-KEM-768 secret key; a file store of signed containers, some marked protected; a bounded table of sessions | availability, and serving what is in its file store.  **Not** the content of firmware |
| **Firmware vendor** | Builds firmware images and signs each one for one device class, with a version and a security epoch. | the SLH-DSA signing key, which is never on the update server | the content of firmware: the vendor's key is the root of trust |
| **Operator** | Provisions each device before deployment (trust anchors, device class, a first accepted image); places signed containers on the server and marks them protected; reads what devices report. | access to devices before deployment, and to the server | provisioning the right trust anchors |
| **Network attacker, on-path** | Sits between a device and the server.  Can read, drop, delay, duplicate, reorder, alter, and inject datagrams, and sees every address, port, and session id. | no key | nothing |
| **Network attacker, off-path** | Sends datagrams from anywhere, with any source address.  Sees none of the traffic, so must know or guess addresses, ports, and session ids. | no key | nothing |

How a device learns that an update exists, and when it decides to fetch one, are outside this ICD.  The device initiates every exchange; the server never contacts a device.

## Deployment setting

Field devices pull their firmware from an update server over a UDP network that loses, duplicates, delays, and reorders datagrams.  The network may be IPv4 or IPv6, and links are typically Ethernet-sized, with a 1500-octet MTU; the reference block size is chosen for that (04-product-line.md PQT-PAR-01).  Nothing below UDP provides security, and the path between a device and its server may cross networks that no one involved controls.

A device:

- has two firmware slots, two copies of a boot control record, storage for both that survives power loss, and a bootloader that runs boot selection before anything else;
- may lose power at any moment, including in the middle of a storage write;
- allocates no memory: every part's state has a size fixed by the build (PQT-REQ-904);
- has a source of fresh randomness for nonces and key encapsulation, and a monotonic clock for timers, both of which its driver supplies to the parts as inputs (PQT-REQ-901, PQT-REQ-903).

An update server serves many devices.  It runs one transfer machine per transfer, each on a fresh port, and one table of sessions shared by all of them.

The concept rests on assumptions recorded in [`../ASSUMPTIONS.md`](../ASSUMPTIONS.md), three of which recur below: the cryptographic primitives behave as ideal functions (A-01); the trust anchors were provisioned with integrity (A-03); and no attacker can write the device's storage (A-07), so the boot control record's check value detects torn writes, not tampering.

## Operational scenarios

Each scenario names a situation, the sequence the composition follows, and what must hold.  The device is a PQ device (PQT-PRF-2) and the server a PQ server (PQT-PRF-4).  At the start of every scenario the device is running an accepted image from its active slot, at version *v*, with rollback floor *f*.

### PQT-OS-01 · A normal update, end to end

**Situation.**  The server holds a container, marked protected, that the vendor signed for the device's class, with version *v′* greater than *v* and security epoch *e′* at least *f*.

**Sequence.**

1. **Handshake.**  The device draws a 32-octet nonce and fresh encapsulation randomness, encapsulates to the server's provisioned public key, and sends KEMINIT to port 69.  The server decapsulates; derives the transcript hash, the session id, the session key, and a confirmation tag; records the session; and answers with KEMREPLY.  The device checks the session id and the confirmation tag, and only then treats the session as established (PQT-REQ-302 to PQT-REQ-305).
2. **Request.**  The device draws a 16-octet transfer nonce and sends an RRQ for the image, in mode `octet`, with `blksize`, `tsize 0`, `pqsid`, and `pqnonce` (PQT-REQ-103).
3. **Decision.**  The server decides the request in the fixed order of D-F1-4: an RRQ, in `octet` mode, for a protected file, naming a live session with well-formed PQ options, inside the served root, existing, and small enough.  It agrees a block size no larger than PQT-PAR-01, states the file's size as `tsize`, accepts the PQ options, derives the transfer keys, and answers with an OACK from a fresh TID (PQT-REQ-201, PQT-REQ-232, PQT-REQ-234, PQT-REQ-236, PQT-REQ-310).
4. **Negotiation.**  The device binds the server's new TID from the OACK and checks the OACK against its request: no option it did not ask for, no block size above the one it asked for, a size its inactive slot can hold, and `pqsid` and `pqnonce` echoed exactly (PQT-REQ-237).  It derives the same transfer keys, which it can do only if both ends saw the same request and agreed the same values (PQT-REQ-308).  Before the device sends anything more, its update agent marks the inactive slot invalid in the boot control record and erases the slot (PQT-REQ-601, PQT-REQ-603).
5. **Transfer.**  The device sends AACK 0.  The server sends the image as ADATA, one block at a time.  The device verifies each block's tag (F4), F1 delivers the block, the agent writes it to the slot, and only then does the device send the AACK for it (PQT-REQ-210, PQT-REQ-401 to PQT-REQ-403; 05-architecture.md).  The block shorter than the agreed block size is the last (PQT-REQ-205, PQT-REQ-407).
6. **End of transfer.**  The server ends **completed** on the final AACK.  The device dallies, ready to resend the final AACK, and ends **completed** when the dally interval ends (PQT-REQ-209, PQT-REQ-212).  Both ends wipe the transfer's keys (PQT-REQ-311).
7. **Readback verification.**  The agent has the slot read back, and F5 judges the octets as stored, not as they arrived (D-F5-3): the vendor's signature over the header, the payload's digest, the device class, the epoch against the floor, and the version against *v*.  The verdict is ACCEPT (PQT-REQ-502 to PQT-REQ-508).
8. **Pending record.**  The agent writes a boot control record that marks the slot valid, records the image's version and epoch, names the slot pending, and grants it the configured number of trial boots.  Once that write is confirmed, the agent reports INSTALLED_PENDING and asks for a reboot (PQT-REQ-602, PQT-REQ-603, PQT-REQ-608).
9. **Trial boot.**  The boot selector finds a valid pending slot, with an epoch at or above the floor and trials left.  It writes the record with one trial fewer, and then boots the pending slot (PQT-REQ-604).
10. **Commit.**  The new image runs, judges itself healthy, and tells its update agent so.  The agent writes a record in which the new slot is active, nothing is pending, the rollback floor is raised to *e′* if that is higher, and the other slot is marked invalid if its epoch is below the new floor.  It then reports COMMITTED (PQT-REQ-606).

**Must hold.**  The device boots only images F5 accepted as read back from storage (05-architecture.md PQT-AP-07).  It never erases or writes its active slot (PQT-REQ-601).  Every storage action completes before the next begins (PQT-REQ-608).

**Ends with.**  The device runs version *v′* from what was its inactive slot.  The old image stays in the other slot until the next update overwrites it; boot selection does not return to it (D-F6-2).

### PQT-OS-02 · A transfer over a lossy network

**Situation.**  As PQT-OS-01, but the network loses, duplicates, delays, and reorders datagrams, never for longer than the retransmission budget of PQT-PAR-06 allows.

**Sequence.**

| What is lost or disturbed | What recovers it |
|---|---|
| KEMINIT, or the KEMREPLY to it | The device resends the identical KEMINIT, with backoff.  The server answers a repeated KEMINIT with the identical KEMREPLY and creates no second session (PQT-REQ-305, PQT-REQ-306). |
| The RRQ | The device's timer resends it. |
| The OACK | The server's timer resends it.  A resent RRQ that reaches port 69 while the transfer is live is discarded, not served a second time (PQT-REQ-216). |
| An ADATA | The server's timer resends it.  The device may resend its previous AACK meanwhile, and the server ignores it, because a sender never resends on a duplicate ACK (PQT-REQ-206). |
| An AACK | The server resends the ADATA.  The device, already waiting for the next block, acknowledges the repeat again without delivering it again (PQT-REQ-207). |
| The final AACK | The server resends the final ADATA, and the device, dallying, acknowledges it again (PQT-REQ-209). |
| A duplicate or late packet of any kind | It is ignored: no block is delivered twice, and nothing is sent in reply to a duplicate ACK (PQT-REQ-206, D-F1-2). |

The retransmission timeout adapts to the round trips each endpoint measures, and doubles on each timeout up to a configured maximum (PQT-REQ-208, D-F1-3).

**Must hold.**  The image arrives byte-identical, each block delivered exactly once and in order.  A delayed or duplicated packet never starts the cascade RFC 1123 §4.2.3.1 describes, in which every later packet is sent twice.

**Ends with.**  As PQT-OS-01, with one exception that no design removes.  If every copy of the final AACK is lost, the server exhausts its retransmissions and ends **abandoned**, while the device, holding every block, ends **completed**.  RFC 1350 §6 says the sender of the last block cannot tell success from failure; this ICD surfaces that uncertainty as its own outcome rather than resolving it (PQT-REQ-212).

### PQT-OS-03 · An interrupted transfer

**Situation.**  Partway through PQT-OS-01 step 5, the path fails for longer than the retransmission budget, or the device cannot store a block, or the device's driver ends the transfer.

**Sequence.**

- **The path fails.**  Each end resends its last packet with backoff.  After PQT-PAR-06 retransmissions of one packet without progress, an end sends ERROR 0 to its peer, which may not arrive, and ends **abandoned** (PQT-REQ-208).  An end that does receive that ERROR ends **aborted** (PQT-REQ-204).  The agent learns that the transfer did not complete and reports TRANSFER_FAILED.
- **Storage fails.**  The agent reports STORAGE_FAILED.  The driver gives F1 a sink error, and F1 sends ERROR 3 to the server and ends **aborted** (PQT-REQ-215, PQT-REQ-608).
- **The device cancels.**  F1 sends the ERROR the driver names to the server and ends **aborted**; the agent reports TRANSFER_FAILED.

In every case the agent returns to idle.  F5 is never asked about the partial image, and would reject it as INCOMPLETE if it were (PQT-REQ-508).

**Must hold.**  The active slot is untouched and the record still names it, so the device keeps running and booting its current image.  The partly written slot is marked invalid, and nothing in it can be booted (PQT-REQ-601, PQT-REQ-605).

**Ends with.**  The device as it was before the update.  TFTP cannot resume a transfer, so a retry is a new transfer from block 1, with a fresh transfer nonce and therefore fresh keys (PQT-REQ-308).  It can use the same session if the server still holds it.  If the server has evicted the session or let it expire, the request for the protected file is refused with ERROR 2 (PQT-REQ-310), and the device needs a new handshake.

### Rejected images

PQT-OS-04 to PQT-OS-07 share a shape.  The handshake and the transfer go exactly as in PQT-OS-01: the server is authenticated, every block's tag verifies, and the transfer completes.  The image is written to the inactive slot and read back, and F5 rejects it.  The agent reports REJECTED with F5's reason, writes no pending record (PQT-SC-603.2), and returns to idle.  The slot stays marked invalid, the floor is unchanged, and the device keeps running and booting its current image.

F5 reports the first reason in the fixed order of D-F5-2, so an image that is wrong in several ways is rejected for one predictable reason (PQT-REQ-507).

### PQT-OS-04 · Rejected: wrong device class

**Situation.**  The container is correctly signed by the vendor, newer than *v*, and at or above the floor, but its header names another device class: the operator placed the wrong file, or the device asked for the wrong one.

**Verdict.**  WRONG_DEVICE (PQT-REQ-503).

**Why the check exists.**  One vendor key signs images for every class of device.  A valid signature says the vendor made the image, not that the vendor made it for this device.

### PQT-OS-05 · Rejected: security epoch below the rollback floor

**Situation.**  The container is correctly signed, for this class, and perhaps newer than *v*, but its security epoch is below *f*.  The vendor has since retired every image of that epoch, and this device has committed an image that raised its floor.

**Verdict.**  ROLLBACK (PQT-REQ-505).  ROLLBACK is checked before NOT_NEWER, so an old image from a retired epoch reports ROLLBACK.

**Why the check exists.**  A signature does not expire.  The epoch is how the vendor says that an image it once signed must never run again, and the floor is how the device remembers it.

### PQT-OS-06 · Rejected: version not newer

**Situation.**  The container is correctly signed, for this class, and at or above the floor, but its version is *v* or lower: the server still offers the image the device already runs, or an older image from a current epoch.

**Verdict.**  NOT_NEWER (PQT-REQ-504).

### PQT-OS-07 · Rejected: bad signature

**Situation.**  The container's signature does not verify, under the provisioned vendor key, over the header: the header was changed after signing, the image was signed by some other key, or the signature octets are damaged.

**Verdict.**  BAD_SIGNATURE (PQT-REQ-502).  In the twin case, the header and signature are intact but the payload was changed, so the payload's hash differs from the header's digest and the verdict is DIGEST_MISMATCH.  A container that is not well formed at all is MALFORMED.

**Why the check exists.**  The transfer was authenticated, and F4 established that the server sent these octets.  F5 establishes what F4 cannot: that the vendor made them (PQT-REQ-502).  Because F5 judges the slot as read back, the same checks also catch a storage fault between writing and booting (D-F5-3).

### PQT-OS-08 · A trial image that never reports healthy

**Situation.**  PQT-OS-01 reaches step 9, but the new image hangs, resets, or runs without ever declaring itself healthy.

**Sequence.**  Each time the device boots, the boot selector finds the pending slot with trials left, persists the count less one, and boots the slot (PQT-REQ-604).  Because the decrement is written before the trial image runs, an image that hangs or resets spends a trial every time.  When the selector finds the count at zero, it clears the pending slot, marks it invalid, and boots the active slot, which still holds version *v* (D-F6-2).  While an image is on trial, its update agent refuses to begin another install (PQT-REQ-603).

**Must hold.**  Boot selection chooses the failed image exactly the configured number of trial boots, and never again (PQT-SC-604.1).  The image runs at most that many times: a power loss after a decrement is written and before the image runs spends that trial too.  The rollback floor is unchanged, because it rises only on commit (PQT-REQ-606), so the old image is still bootable.

**Ends with.**  The device back on version *v*, with the other slot invalid.  What "healthy" means is the running image's own judgment, and this ICD does not define it.  The revert is visible in the boot control record, but D-F6-3 defines no report for it.

### PQT-OS-09 · Power loss during an install

**Situation.**  Power fails at an arbitrary point between PQT-OS-01 step 4 and step 10, including in the middle of a storage write.

**Sequence.**  What the device boots next:

| Power fails | Current record at the next boot | The boot selector boots |
|---|---|---|
| before, or while, the agent writes the record that invalidates the inactive slot | the previous record: a torn copy fails its check value and is ignored | the active slot, version *v* |
| while the inactive slot is erased, written, or read back | the invalidating record | the active slot |
| while the agent writes the pending record | the invalidating record | the active slot; the accepted image goes unused, and the install must be repeated |
| after the pending record is written | the pending record | the pending slot, on trial: the image was accepted before the record named it |
| while the boot selector writes the decremented trial count | the record before the decrement | nothing yet: it makes the same choice again |
| after the boot selector writes the decremented trial count, before the trial image runs | the decremented record | the pending slot again while trials remain; otherwise the active slot, version *v*.  The interrupted trial is spent |
| while the agent writes the commit record | the trial record | the pending slot again while trials remain, so a healthy image commits on its next run; otherwise the active slot, version *v* |

**Must hold.**  After a power loss at any point, the selector boots a slot that holds an image F5 accepted (PQT-REQ-605).  Two properties of the design give this.  The record is kept in two copies and every write goes to the copy that is not current, so a torn write leaves the previous record current (PQT-REQ-602).  And a slot is marked invalid before a single octet of it is erased, and marked valid only after F5 has accepted what was read back from it (D-F6-3).

**Ends with.**  The device running either version *v* or, after a successful trial, version *v′*, and never anything else.

## Threat scenarios

Each threat scenario names the attacker, the attack, what stops it, and what the attacker can still do.  What the attacker can still do is collected in [Residual risks](#residual-risks).

### PQT-TS-01 · Tampering in flight

**Attacker.**  On-path.

**Attack.**  Alter packets as they pass: the payload or block number of an ADATA, an AACK, the RRQ, the OACK, the KEMINIT, or the KEMREPLY.  Or reflect a tagged packet back at the endpoint that sent it.

**What stops it.**

- An altered ADATA or AACK fails its tag.  F4 drops it, F1 never sees it, nothing is sent in reply, and the sender's timer resends the genuine packet (PQT-REQ-401 to PQT-REQ-403).
- The RRQ and the OACK carry no tag, but both are bound into the transfer keys.  If either is altered in flight, the two ends derive different keys and every tagged packet fails (PQT-REQ-308).  An OACK whose `pqsid` or `pqnonce` was altered is refused outright (PQT-REQ-237).
- An altered KEM ciphertext decapsulates to an unrelated secret, so the server's confirmation tag fails at the device; an altered KEMREPLY fails the same check.  The device discards the reply and keeps waiting for a genuine one (PQT-REQ-304).
- DATA and ACK are tagged under different keys, so a reflected ADATA arrives at a sender and a reflected AACK at a receiver, and F1 ignores both (D-F4-3, D-F1-2).
- If every check above were defeated, F5 would still refuse an image the vendor did not sign (PQT-REQ-502).

**What remains.**  The attacker can stop the transfer.  Every dropped packet counts, and at PQT-PAR-07 failures the transfer ends **aborted** with ERROR 2 (PQT-REQ-404).  It cannot make the device act on a single altered octet.  PQT-RR-02, PQT-RR-03.

### PQT-TS-02 · Downgrade

**Attacker.**  On-path; or nobody at all, when a server without the PQ feature answers.

**Attack.**  Make the device complete an unauthenticated transfer.  RFC 2347 lets a responder omit any option, so the attacker tries to make the PQ options disappear.

| Attempt | Result |
|---|---|
| Strip `pqsid` and `pqnonce` from the OACK | The device refuses the OACK with ERROR 8 and ends **aborted** (PQT-REQ-309, D-F1-6). |
| Answer the RRQ with DATA block 1 and no OACK, as a server that negotiates nothing would | The device refuses with ERROR 8 (PQT-SC-309.1). |
| Strip the PQ options from the RRQ | The server refuses a protected file with ERROR 2 (PQT-REQ-310).  For any other file it answers without them, and the device refuses that answer as above. |
| Inject plain DATA or ACK into an authenticated transfer | F4 drops it (PQT-REQ-309, PQT-REQ-403). |
| Answer the KEMINIT with an ERROR, as a server without the PQ feature does | The handshake fails, and the device sends no request without a session (PQT-SC-302.1). |
| Offer another handshake version or suite | There is only one; anything else fails to decode (PQT-REQ-110). |

**What stops it.**  The device's own policy, the PQRequired feature, which the device profile selects for exactly this reason (04-product-line.md).  A device that merely prefers authentication can be talked out of it by anyone on the path.

**What remains.**  Each attempt ends the transfer: a downgrade attack becomes a denial of service.  PQT-RR-02.

### PQT-TS-03 · Replay of an old, correctly signed image

**Attacker.**  Whoever chooses what the server serves: a compromised server, or an operator's mistake.  Or an on-path attacker replaying recorded traffic.

**Attack.**  Serve a container the vendor signed in the past, perhaps one with a known vulnerability; its signature still verifies, because signatures do not expire.  Or replay a recorded handshake or transfer to the device.

**What stops it.**

- An image whose version is not above the running version is rejected NOT_NEWER (PQT-REQ-504), and one whose epoch is below the floor is rejected ROLLBACK (PQT-REQ-505).
- The floor rises when an image is committed (PQT-REQ-606).  Once a device commits an image of a new epoch, no image of an older epoch is accepted again, however validly signed.
- A recorded KEMREPLY does not match the transcript of a new handshake, whose device nonce is fresh, so it fails the device's check (PQT-REQ-303, PQT-REQ-304).
- Recorded ADATA was tagged under the keys of a transfer with a different transfer nonce, so it fails its tag (PQT-SC-308.2).  Within one transfer, block numbers never wrap, so an old block cannot pass as a new one (PQT-REQ-211).

**What remains.**  Replayed to the server instead, a recorded request derives the keys of the transfer it began, so the server runs that transfer again; the device is not exposed (PQT-RR-15).  The device cannot learn which image is the newest, so whoever controls the server can steer it to any image newer than the running one and not below its floor: from version 5 to a vulnerable version 6 when version 7 is out, as long as version 6's epoch is not below the device's floor.  The epoch protects a device only once it has committed an image of the new epoch.  PQT-RR-07.

### PQT-TS-04 · Compromised update server

**Attacker.**  Holds the server's KEM secret key, and controls the server's file store and its answers.

**What it can do.**  Everything the genuine server can: complete handshakes, which authenticate it as the server; serve any octets with valid tags; choose which signed container answers each request; withhold updates; refuse or delay service.  It sees every request, as the genuine server does.

**What it cannot do.**

- Make a device accept an image the vendor did not sign.  The signing key is never on the server, and F5 checks the signature against a vendor key the device was provisioned with (PQT-REQ-502; 05-architecture.md PQT-AP-08).
- Make a device accept a signed image for another class, an image not newer than the running one, or one below the floor (PQT-REQ-503 to PQT-REQ-505).
- Change a device's trust anchors, which no protocol exchange can do (PQT-REQ-301).
- Make a device keep an image that fails its trial (PQT-REQ-604).

**What remains.**  Freezing a device on its current image, and choosing among newer signed images (PQT-RR-07).  Recovery is expensive: the server's public key is a trust anchor, so replacing a compromised server key means provisioning every device again (PQT-RR-08).

### PQT-TS-05 · KEMINIT flood against the session table

**Attacker.**  Off-path is enough.  A KEMINIT goes to the well-known port 69, needs no session and no TID, and can carry any source address.

**Attack.**  Send well-formed KEMINITs at a high rate.

**What happens.**  ML-KEM decapsulation does not fail on a ciphertext nobody intended; it yields an unrelated secret.  So the server answers every well-formed KEMINIT, spending one decapsulation and the key schedule on each, and records a session for each (D-F3-4).  The table holds at most PQT-PAR-08 sessions, and a new session arriving at a full table evicts the oldest (PQT-REQ-307).  A flood of PQT-PAR-08 KEMINITs between a device's handshake and its request evicts the device's session, and its request for a protected file is refused with ERROR 2 (PQT-REQ-310).  The device can run a new handshake, and lose that session the same way while the flood lasts.  A server built with RefuseWhenFull refuses instead of evicting: once the flood has filled the table, every new handshake goes unanswered until the flood's sessions die, while sessions already made survive.

**What is bounded.**  Memory: the table's size is a build constant (PQT-REQ-904).  Amplification: a KEMREPLY is 44 octets, sent in answer to a KEMINIT of 1,124 octets, so the server cannot be used to multiply traffic toward a forged source address.  A repeated KEMINIT takes no second entry (PQT-REQ-305).

**What is not bounded.**  The rate of decapsulations the server performs.  Evicting and refusing are both denial of service, and which to prefer is the server designer's choice: the reference server evicts, and a build with RefuseWhenFull refuses (PQT-REQ-307).  PQT-RR-04.

### PQT-TS-06 · Forged ERROR

**Attacker.**  On-path; or off-path, if it can forge source addresses and knows or guesses the ports in use.  During a transfer those are two 16-bit values, the server's TID and the device's port.  During the handshake the server's end is the well-known port 69, so only the device's port is unknown.

**Attack.**  Send an ERROR that appears to come from the peer.

**What happens.**  ERROR is not authenticated (D-F4-3).  A transfer that receives an ERROR from its peer ends **aborted** (PQT-REQ-204), and a handshake that receives one from the server's endpoint ends FAILED(aborted) (D-F3-1).  Nothing is accepted because of it: the device installs nothing from a transfer that did not complete (PQT-REQ-508).  Two cases do no harm at all.  An ERROR that arrives while the device dallies after the final block leaves its transfer **completed** (D-F1-1).  An ERROR from any source other than the peer is answered with ERROR 5 to that source and changes nothing (PQT-REQ-202).

**Why ERROR is not tagged.**  ERRORs are sent before any keys exist (every refusal of a request), to hosts that have none (ERROR 5 to a stranger), and by peers whose keys may be what went wrong.  D-F4-3 records the decision.  PQT-RR-01.

## Authentication is one-way

The handshake authenticates the update server to the device.  Nothing authenticates the device to the server (PQT-REQ-312).  The device encapsulates to the server's public key, and only the holder of the matching secret key can produce the confirmation tag.  The server's public key is a public value, so any party can complete a handshake with the server, obtain a session, and request any file, protected or not.  Nothing in the exchange identifies the device.

For a firmware download this is a defensible choice.  The image's integrity is the device's concern, and the vendor's signature protects it end to end, whoever downloads it and whoever serves it.  What follows from the choice:

- **The server cannot restrict which devices fetch which images.**  A protected file is one served only over an authenticated transfer, not one served only to entitled devices ([`02-domain.md`](02-domain.md) PQT-DOM-040).
- **The server cannot attribute a request to a device.**  A server log saying that a device fetched an image is not evidence of which device it was, nor, since the server can be left uncertain at the end of a transfer (PQT-OS-02), that the device received it.
- **The server can apply no per-device policy.**  Rate limits, staged rollouts, and quotas have no device identity to rest on.
- **Firmware must be treated as public.**  Anyone can fetch it.

A deployment that needs any of these needs device credentials and mutual authentication, which this design does not have.

## What the PQ layer does not provide

- **Confidentiality.**  F4 tags DATA and ACK; it does not encrypt them.  The image crosses the network in the clear, and so do filenames, options, and sizes.  With one-way authentication, the image is also available to anyone who asks the server for it.
- **Device authentication.**  As above.
- **Availability.**  A forged ERROR ends a transfer (PQT-TS-06).  So does dropping packets until the retransmission budget is spent, and so does a stream of forged packets reaching PQT-PAR-07 (PQT-REQ-404).  A KEMINIT flood can keep a device from holding a session (PQT-TS-05).  None of these makes the device accept anything, and each is a stated residual risk.
- **Resistance to traffic analysis.**  An observer learns which devices update, when, which file each fetches, and how large it is: `tsize` is in the clear.
- **Freshness.**  The device learns that an image is newer than the one it runs, never that it is the newest (PQT-TS-03).
- **Security from transfer identifiers.**  A TID is a 16-bit port, visible to anyone on the path and guessable by anyone off it.  RFC 1350 offers it to keep transfers from colliding, and this ICD claims nothing more for it (PQT-REQ-201).  In an authenticated transfer the tags do what the TID cannot.  In a base transfer nothing does.

## Residual risks

| Id | Risk | Who can realize it | Consequence | Why it is accepted | See |
|---|---|---|---|---|---|
| PQT-RR-01 | A forged ERROR ends a transfer or a handshake | on-path; off-path with forged addresses and known or guessed ports | the update fails and must be retried; the device keeps its image | ERROR cannot be tagged without a second, unkeyed path for the cases that have no keys (D-F4-3) | PQT-TS-06 |
| PQT-RR-02 | Dropped or delayed packets end a transfer | on-path | the transfer ends abandoned or aborted; the device keeps its image | no protocol keeps working over a path the attacker controls | PQT-OS-03, PQT-TS-02 |
| PQT-RR-03 | Forged tagged packets from the peer's TID end a transfer once they reach PQT-PAR-07 | on-path; off-path as for PQT-RR-01 | the transfer ends aborted with ERROR 2; the device keeps its image | a sustained stream of failures is treated as an attack and ended visibly; it is no easier than PQT-RR-01 | PQT-TS-01, PQT-REQ-404 |
| PQT-RR-04 | A KEMINIT flood evicts live sessions, or with RefuseWhenFull blocks new ones, and consumes the server's computation | off-path | devices' requests for protected files are refused, or their handshakes go unanswered, until the flood ends | memory is bounded; evicting and refusing are both denial of service, and the server designer chooses between them | PQT-TS-05, PQT-REQ-307 |
| PQT-RR-05 | Firmware is readable by anyone | on-path; anyone who can reach the server | the image's contents are disclosed | no encryption, by design; the vendor treats firmware as public | PQT-REQ-401 |
| PQT-RR-06 | The server cannot tell which device is asking | anyone | no per-device access control, attribution, or policy at the server | one-way authentication, by design | PQT-REQ-312 |
| PQT-RR-07 | Whoever controls the server can withhold updates, or choose among newer signed images | a compromised server; an operator's mistake | the device stays on an old image, or installs one that is newer but not the newest | F5 enforces increasing versions and the floor, not freshness | PQT-TS-03, PQT-TS-04 |
| PQT-RR-08 | The server's public key cannot be replaced over the network | whoever obtains the server's secret key | that party can authenticate as the server until every device is provisioned again | trust anchors that a protocol exchange could change would be anchors an attacker could change (PQT-REQ-301) | PQT-TS-04 |
| PQT-RR-09 | Whoever holds the vendor's signing key decides what every device accepts | whoever obtains the signing key | images every device of a class accepts, including one with a version or epoch so high that no later genuine image is accepted | the vendor's key is the root of trust, and it cannot be replaced over the network either | PQT-REQ-301, PQT-REQ-502 |
| PQT-RR-10 | Traffic analysis | on-path | the observer learns who updates, when, to what, and how large | not a goal of this design | |
| PQT-RR-11 | A base transfer has no integrity at all | on-path; off-path that guesses the TID pair | a device of a Base profile can be given any file | the Base profiles are plain TFTP, and a TID avoids collisions, nothing more (PQT-REQ-201) | 04-product-line.md PQT-PRF-1, PQT-PRF-3 |
| PQT-RR-12 | An image that reports itself healthy when it is not is committed | the image itself | the floor rises, and the device does not return to the old image | health is the running image's own judgment, and this ICD does not define it | PQT-OS-08, PQT-REQ-606 |
| PQT-RR-13 | Tag verification leaks timing | an attacker who can measure response times | forged tags become easier to find | constant-time comparison is an implementation obligation, which a protocol-level specification cannot check (PQT-REQ-406) | PQT-REQ-406 |
| PQT-RR-14 | An attacker who can write device storage defeats the boot control record and the slots | local or physical access | anything | outside this concept: the record's check value detects torn writes, not tampering (A-07) | PQT-REQ-602 |
| PQT-RR-15 | A recorded PQ request, replayed to the server while its session lives, starts a transfer under the original transfer's keys | on-path | the server runs a transfer it has already run: it re-sends a file, or, in a build with Write, accepts a recorded upload again over any newer copy | the device, which chooses a fresh `pqnonce` for every request, is not exposed; no profile selects Write; whether the server adds freshness of its own is the server designer's choice, and a question for the red team (Joe Kiniry, 2026-12-04) | PQT-TS-03, PQT-REQ-308, D-F3-3 |

<!--
Local Variables:
auto-fill-function: nil
End:
-->
