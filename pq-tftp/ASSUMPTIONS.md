# Assumptions

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](LICENSE)  

---

Every claim the ICD makes about this system holds only if the assumptions below hold.  Each is stated so that it can be checked, or at least argued about, and each says what fails if it is false.  A specification or proof of any part should name which of these it relies on.

| Id | Assumption | If it is false | Relied on by |
|---|---|---|---|
| A-01 | The cryptographic primitives behave as ideal functions: the KEM's shared secret is unknown to anyone without the secret key; a MAC tag cannot be produced without the key; a signature cannot be produced without the signing key; the hash has no collisions anyone can find; the KDF's outputs are independent.  The trace corpus reads them this way (Dolev-Yao), and the nominal instantiation (ML-KEM-768, SLH-DSA-SHA2-128s, SHA-256, HKDF-SHA-256, HMAC-SHA-256) is believed to meet it, including against an adversary with a quantum computer.  Specifying or verifying the primitives themselves is out of scope. | Every PQ claim: server authentication, block integrity, image authenticity | F3, F4, F5; PQT-REQ-303, 304, 308, 401, 402, 502 |
| A-02 | The randomness the driver supplies (TIDs, the handshake nonce, the KEM entropy, the transfer nonce) is fresh and unpredictable to the adversary. | Predictable KEM entropy reveals the session key.  A repeated transfer nonce lets tagged blocks from one transfer be replayed into another.  Predictable TIDs make spoofed packets easier, though TIDs are not a security mechanism in any case | F3, F4, drivers; PQT-REQ-201, 303, 308, 903 |
| A-03 | The device's trust anchors (the server's KEM public key and the vendor's signature key) are installed correctly before deployment and cannot be changed afterward except by physical access.  They are public values; their integrity is what matters, not their secrecy. | An adversary who can replace an anchor can impersonate the server or sign firmware | F3, F5; PQT-REQ-301 |
| A-04 | The server's KEM secret key and the vendor's signing key are kept secret by their holders. | A stolen server key lets the thief act as the update server, which still cannot install anything the vendor did not sign.  A stolen signing key defeats F5 entirely | F3, F5 |
| A-05 | The vendor signs only images it intends devices to run, with the right device class, version, and security epoch. | F5 accepts what the vendor signs.  It cannot tell a mistaken signature from an intended one | F5 |
| A-06 | `now_ms` counts milliseconds modulo 2³², so it passes from 2³² − 1 to 0 about every 49.7 days; between two readings given to one part it advances by less than 2³¹.  No interval a part measures reaches 2³² ms: no round-trip sample, and no responder entry's age before `pqt_hs_resp_expire` wipes it.  An interval that crosses the wrap is expected, and is computed correctly modulo 2³² (PQT-TR-F3-016). | An interval of 2³² ms or more would be read as a shorter one: a stale sample as a fresh one, or a dead responder entry as live.  The driver's call to `pqt_hs_resp_expire` at least once per `session_lifetime_ms`, which is below 2³¹, wipes every entry before its age can reach 2³² | F1, F3; D-F1-3, D-F3-4 |
| A-07 | Storage fails by stopping: a write that is interrupted leaves its target partly old and partly new, and a later read returns what is there.  The boot record's CRC detects such torn writes.  It is not a defense against an adversary who can write storage, and nothing in this design is: such an adversary already controls the device. | A torn boot record copy might pass its check (with probability about 2⁻³²), and boot selection would act on a corrupted record | F6; PQT-REQ-602, 605 |
| A-08 | The boot selector runs from storage the update process cannot write, and it runs before any updatable code. | An update could replace the logic that decides what to boot, and every F6 guarantee would be void | F6; PQT-REQ-604, 607 |
| A-09 | The running image reports `HEALTH_OK` only when it is working.  What "working" means is the application's definition, not this design's. | A broken image that reports itself healthy is committed, and the previous image is no longer a fallback | F6; PQT-REQ-603 |
| A-10 | The network may lose, duplicate, reorder, and delay datagrams, and an adversary on the path may read, drop, alter, and inject any of them.  The base TFTP requirements are stated for a network that loses, duplicates, reorders, and delays, without an adversary.  The PQ requirements are stated with one. | (This assumption is what the requirements are stated against; it is the threat model, not a hope.) | all |
| A-11 | The driver performs actions in the order a part emits them, completes each storage action before the next event, and gives every event to the component it belongs to. | Ordering guarantees (keys before the first tagged packet, storage before acknowledgment, invalidation before erasure) are lost | drivers; 07-c-api.md §8 |

<!--
Local Variables:
auto-fill-function: nil
End:
-->
