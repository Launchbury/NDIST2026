# ICD Layer 7: The C API and its ABI rules

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

The headers in [`c-api/include/pqtftp/`](c-api/include/pqtftp/) are the concrete form of every interface in [`05-architecture.md`](05-architecture.md).  This document states the rules that make an implementation of a header, in any language, interchangeable with any other implementation of it.  A part that follows these rules can be linked into a composition with parts written in other languages, and no part can tell which language its neighbors are in.

The headers say *what* each function does, in prose contracts.  They deliberately contain no formal contract language.  Writing that is the exercise.

## 1. The binding language is C11

Each header compiles on its own as strict C11 (`tools/check-c-api.sh` checks this).  The API is C alone: the headers hold nothing for C++, and nothing checks them as C++.  A part written in another language implements the functions its header declares with the C calling convention of the target platform, and declares the header's records with C layout.

| Language | Declares records with | Exports functions with |
|---|---|---|
| C | the header itself | the header's declarations, as written |
| Rust | `#[repr(C)]` structs; fieldless enums become the header's fixed-width integer types, never Rust `enum` | `#[no_mangle] pub extern "C" fn` |
| Ada, SPARK | records with `Convention => C`; GCC's `-fdump-ada-spec` generates a starting point (`check-c-api.sh` step 2) | `Export => True, Convention => C, External_Name => "pqt_..."` |
| Zig | `extern struct` | `export fn` |
| Others | whatever produces C layout and the C calling convention | as the language provides |

`tools/abi-smoke.rs` is a small Rust program that declares a few records and functions by hand and links against the C skeleton.  It shows the pattern; a full Rust part would declare every record of the headers it uses.  Generated bindings (bindgen, for example) are equally acceptable.

## 2. Types that cross the boundary

- **Integers are fixed-width**: `uint8_t` to `uint32_t` and `int32_t`, with `size_t` the one exception.  No `int`, `long`, or `enum` type appears in a record or a signature.
- **The ABI is per target.**  `size_t` and pointers have the target's width, so a record that holds them (`pqt_bytes`, and every record containing one) has one layout per target triple and data model: `pqt_packet` is 680 octets on x86-64 and 340 on i386.  Parts linked into one composition are built for the same target, which a single link step enforces in practice.  Nothing in the API is meant to cross between targets in memory; datagrams and stored records cross on the wire and in storage, in the encodings D-F2-1, D-F2-2, and D-F6-1 fix.  Enumerations are sets of named constants for a fixed-width typedef, so a binding sees the same size everywhere.
- **Booleans are `pqt_flag`**, a `uint8_t` holding 0 or 1, never C `bool`.
- **Records are flat.**  No unions and no bitfields.  Where a record could have been a union (a packet, an action, an event), it is a struct whose fields are all present, and those not named for its kind are zero.
- **Reserved fields are zero.**  A caller sets them to zero; a callee may reject a nonzero one with `PQT_E_INVALID_ARGUMENT`.
- **Pointers appear in records only as byte spans** (`pqt_bytes`), as the immutable strings of `pqt_component_info`, and as the function table of `pqt_crypto_ops`.  Everything else is plain data and may be copied freely, including between languages.
- **Octet strings are `pqt_bytes`** (borrowed, read-only) or `pqt_buf` (caller-owned output).  Fixed-length secrets and keys are arrays inside records.
- **Opaque handles** (`pqt_xfer *`, `pqt_hs *`, and so on) are pointers into memory the caller provided.  Their layout is the implementation's business.

## 3. Memory

No part allocates (PQT-REQ-904).  Each stateful component exports `pqt_<x>_state_size(...)`, a function of build parameters only.  The caller provides at least that many octets, aligned to `PQT_STATE_ALIGN` (16), and the component's initializer returns a handle into them.  The handle is valid until the caller reuses the memory.

A part keeps no global mutable state.  Two instances of a component share nothing, so they may be used from different threads.  One instance is not reentrant: a caller makes one call at a time on it.

## 4. Errors

Every function that can fail returns `pqt_status` (PQT-REQ-906).  Nothing else crosses the boundary as an error: no `errno`, no `longjmp`, and no exception or panic of any language.  A Rust part either builds with `panic = "abort"` or wraps each exported function in `catch_unwind`; an Ada part handles every exception before returning; a part in any other language likewise lets nothing unwind across the boundary.  The same holds of the functions of a `pqt_crypto_ops` table, which cross the boundary the other way.

A **precondition failure** returns `PQT_E_INVALID_ARGUMENT` or `PQT_E_STATE`, writes no actions, and leaves the instance as it was.  This matters for composition: a driver that makes a mistake learns of it without corrupting the part.

`PQT_E_INTERNAL` means the implementation found its own invariant broken.  The instance must then be discarded.

## 5. Lifetimes

Four rules, and every span in the API follows one of them:

1. **Spans passed in are borrowed for the call.**  The callee may read them until it returns, and must not keep the pointer in its state after it returns.  If it needs the octets later (the transfer machine keeps its request to retransmit it), it copies them into its own state.  It may return the pointer as a view, under rule 3.
2. **Spans returned that point into the instance's state are valid until the next call on that instance.**  A driver that needs them longer copies them.  In practice the driver performs each action at once: it encodes a SEND's packet into a datagram before it calls the part again.
3. **Spans returned as views of an input are valid exactly as long as the caller keeps that input's storage.**  The caller must keep it until it has performed every action, and used every output, that views it.  The views are fixed, and the headers state each one:

   | Function | Returned span | Views |
   |---|---|---|
   | `pqt_decode` | every span of `*out` | the `datagram` argument |
   | `pqt_integ_unwrap` | every span of `*plain` | the spans of `*received` |
   | `pqt_integ_wrap` | every span of `*wrapped` but the tag | the spans of `*plain`; the tag is in the layer's state (rule 2) |
   | `pqt_xfer_step` | a `DELIVER` action's `data` | the payload of the event's packet |
   | `pqt_update_step` | a `WRITE_SLOT` action's `data` | the `CHUNK` event's `data` |

   Every other returned span follows rule 2.  This is why no part's state needs room for more than its own bounded records: F6's state does not depend on the slot's capacity, and F4's does not depend on the block size.
4. **Objects a part is given at initialization by pointer** (the crypto provider, the trust anchors, the device state) **must outlive the instance.**  The headers say which.

All four rules hold within one target: parts that are linked together are built for the same target triple and data model, so that pointers and `size_t` have one size among them (section 2).

## 6. Steps and actions

A state machine's step function takes one event and writes actions into a caller-provided array, with its capacity and a count:

```c
pqt_status pqt_xfer_step(pqt_xfer *m, const pqt_xfer_event *ev,
                         pqt_xfer_action *acts, size_t cap, size_t *n_acts);
```

- Each header defines `*_ACTIONS_MAX`.  A caller that provides that many slots never sees `PQT_E_CAPACITY`.
- The actions are in the order the driver must perform them.  Order carries meaning: `NEGOTIATED` before the `SEND` it governs, `DELIVER` before the `ACK` that acknowledges it, `CANCEL_TIMER` before `DONE`.
- On any status other than `PQT_OK`, `*n_acts` is 0.

## 7. Composition

**Component identity.**  Every part exports `const pqt_component_info *pqt_<part>_info(void)`, returning static data: the part (`"F1"` to `"F6"`), a name, free text describing the implementation, and the build parameters it was built with.

**Agreement check.**  Before a composition runs, its driver calls every component's `info` and refuses to start unless all report equal values in every field of `pqt_build_params` but `api_version`, the same MAJOR version in `api_version`, and a features word that meets every constraint of 04-product-line.md (PQT-REQ-235).  The parameters are constants of a build, so two components that disagree were built for different products, and composing them would let one accept what another cannot hold.

**Symbols.**  Each part is one library that exports exactly the functions its header declares, all prefixed `pqt_`, and no other `pqt_` symbol.  A composition links one library per part.  `tools/check-c-api.sh` step 3 links a translation unit that references every declared function against a skeleton with one definition of each, so a missing or duplicated function is a link error.  An extra one links cleanly, so the step then lists the `pqt_` symbols the skeleton's objects export and requires them to be exactly the declared functions.

**Any combination.**  Since no part calls another (05-architecture.md), any choice of implementations, one per part, links into a working composition.  A workshop composition might take F2 from SPARK, F1 from Rust, F3 and F4 from C over a verified crypto library, F5 from Lean-extracted C, and F6 from Zig.

## 8. Driver loops

The drivers are not parts, and no one needs to specify them formally for the workshop.  Their only obligation is to perform actions in order and to feed every event to the component it belongs to.  In outline:

```
device update, after the handshake is ESTABLISHED:
  start F1 initiator(RRQ with blksize, tsize 0, pqsid, pqnonce; pq_required = 1)
  perform its actions
  loop:
    wait for a datagram, a timer expiry, or a storage completion
    datagram from src (kept until every action that views it is performed):
      (pkt, err) = F2.decode(datagram, limits from F1's agreed values)
      cls = F1.tid_check(src)
      if cls is FOREIGN: send the reply ERROR 5 to src; continue
      if F4 is keyed:
        (verdict, plain) = err ? F4.note_malformed() : F4.unwrap(pkt)
        if verdict is DROP:  continue                          -- F1 sees nothing
        if verdict is ABORT: event = CANCEL(2)
        if verdict is PASS:  event = PACKET(src, plain)        -- never pkt itself
      else:
        event = err ? MALFORMED(src, err) : PACKET(src, pkt)
      with now_ms
    timer expiry: event = TIMER(generation), with now_ms
    acts = F1.step(event)
    for each action, in order:
      SEND(dest, pkt):   if F4 is keyed and has not returned ABORT, pkt = F4.wrap(pkt)
                         send F2.encode(pkt) to dest
      SET_TIMER(ms, g):  arm the one timer for ms, remembering g
      CANCEL_TIMER:      disarm it
      BIND_PEER(dest):   remember the peer
      NEGOTIATED(a):     if a.pq: keys = F3.transfer_keys(request, a); F4.init(keys); wipe keys
                         F6.step(INSTALL_BEGIN(a.tsize)), completing its storage actions
                         if F6 did not reach RECEIVING (TOO_LARGE, BUSY_IN_TRIAL, STORAGE_FAILED):
                           perform none of the remaining actions of acts;
                           acts = F1.step(SINK_ERROR(3)) and perform those instead
      DELIVER(n, data):  F6.step(CHUNK), completing its storage actions
                         on any report from F6: as for NEGOTIATED, SINK_ERROR(3) instead of going on
      DONE(outcome):     F6.step(INSTALL_END(outcome)); then READBACK, F5, VERDICT as F6 asks,
                         or STORAGE_DONE(storage_ok 0) if the read fails
                         F4.wipe(); F3.wipe() once no further transfer will use the session
```

**Wiping** (PQT-REQ-311).  The driver wipes every key it holds as soon as nothing needs it, on every path, failures included.  It wipes the copy of the transfer keys it passed to `F4.init` at once; F4's instance at `DONE`, whatever the outcome; the device's F3 instance once no further transfer will use the session, and on `FAILED`; and, on a server, each F4 instance at its transfer's `DONE`, the responder's dead sessions by calling `pqt_hs_resp_expire` at least once per `session_lifetime_ms`, and the whole responder by `pqt_hs_resp_wipe` at shutdown.  A responder entry that is replaced or evicted is wiped by F3 itself (D-F3-4), and so is every secret a call computes and does not keep, before the call returns, whatever path it returns by: a KEMINIT refused at a full table included.  After a `*_wipe`, every call on that instance but another wipe returns `PQT_E_STATE`, and a second wipe does nothing.

The server's loop is the same shape, with one machine per transfer, `REQUEST_DATA` answered by reading the file and stepping F1 with `DATA_READY`, and requests at port 69 handled by F3 and F1's request decision as 05-architecture.md describes.

## 9. What `tools/check-c-api.sh` establishes

| Step | Establishes |
|---|---|
| 1 | every header compiles on its own as strict C11, with warnings as errors, under every C compiler found |
| 2 | GCC's Ada spec generator accepts the headers |
| 3 | every declared function has exactly one definition in the skeleton, and everything links |
| 4 | a Rust program binding a sample of the API links against the skeleton and reads the build parameters correctly |
| 5 | every header and every skeleton source compile under clang's `-Weverything` with warnings as errors, so no warning clang knows of fires on the material provided |
| 6 | the Clang Static Analyzer, with its `core`, `unix`, `deadcode`, `security`, `nullability`, `optin.portability`, and `valist` checkers and its findings promoted to errors, reports nothing on any skeleton source or on the umbrella header |

Steps 5 and 6 turn off one warning, `-Wpoison-system-directories`.  Apple's clang raises it whenever `/usr/local/include` is on the search path, which Homebrew arranges; it describes the host, not the headers, and it does not fire elsewhere.

It establishes nothing about behavior.  Behavior is what the trace corpus judges ([`../traces/README.md`](../traces/README.md)).

It also does not establish layout agreement for every language.  Step 2 generates Ada specifications but links no Ada; step 4 binds a sample of the API from Rust, not every record; nothing tests Zig.  A group implementing a part in another language should check its own records' sizes, alignments, and field offsets against the C compiler's for its target, for example with `offsetof` and `_Static_assert` on the C side and the language's own layout queries on the other.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
