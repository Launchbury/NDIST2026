# The PQ-TFTP trace corpus

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

A trace is one run of one part: the inputs it is given, step by step, and the outputs it must produce at each step.  The corpus is how a specification, a model, or an implementation of a part is judged against the ICD, whatever language it is written in.  A TLA+ model, a Lean model, and a Rust implementation of F1 all answer to the same traces.

Every part is a function from (state, input) to (state, outputs), and every source of time and randomness is an input (PQT-REQ-901, PQT-REQ-903).  That is what makes a trace mean one thing: given its inputs, there is exactly one right list of outputs.

## Using the corpus

| You have | Use a trace by |
|---|---|
| an implementation | driving it with each step's input through the C API, and comparing what it emits with the step's output |
| an executable model | the same, through whatever interface the model has |
| a specification that is not executable | showing that the trace is a behavior the specification permits (`accept`), or one it forbids (`reject`) |

`tools/validate-traces.py` checks that every trace in [`corpus/`](corpus/) is well formed: that it parses, uses only the vocabulary below, cites criteria that exist in [`../icd/03-requirements.md`](../icd/03-requirements.md), and defines every symbol it uses.  It does not run anything.

## Verdicts

- **`accept`**: a conforming part, given these inputs, produces exactly these outputs, at every step.
- **`reject`**: a conforming part, given these inputs, does **not** produce these outputs: at some step at least, what it emits differs from what the trace shows.  A reject trace records a plausible mistake.

## File layout

One trace per file, `corpus/<id>.json`, where `<id>` is the trace's identifier in lowercase.  Identifiers are `PQT-TR-<part>-<nnn>`, with `<part>` one of `F1` to `F6` or `SYS`.

```json
{
  "format": "pqt-trace/1",
  "id": "PQT-TR-F1-004",
  "title": "A duplicate ACK causes no retransmission",
  "part": "F1",
  "subject": "endpoint",
  "verdict": "accept",
  "witnesses": ["PQT-SC-206.1"],
  "description": "One or two sentences of plain prose.",
  "endpoints": { "device": "192.0.2.10:3001", "server": "192.0.2.1:69", "server_tid": "192.0.2.1:4001" },
  "symbols": { },
  "setup": { },
  "steps": [
    { "in": { }, "out": [ ] }
  ]
}
```

| Field | Meaning |
|---|---|
| `format` | always `pqt-trace/1` |
| `id`, `title`, `part`, `verdict` | as above |
| `subject` | which interface the trace drives (next section) |
| `witnesses` | the criteria (`PQT-SC-nnn.k`) the trace bears on; at least one |
| `description` | what the trace shows, in plain prose |
| `endpoints` | names for transport endpoints, each `address:port`; actions and events use the names |
| `symbols` | names for octet strings whose value is abstract (section "Symbolic values"); may be omitted |
| `setup` | the configuration the subject is created with |
| `steps` | the inputs and outputs, in order |

Each step may also carry `"status"`, the `pqt_status` the call returns, written without its prefix (`"OK"`, `"E_STATE"`, ...).  Omitted, it is `"OK"`.  A step may carry `"note"`, prose that changes nothing.

## Builds

A part is compiled with a features word, which its `info` function reports, and two parts consult it while they run.  F1, starting a transfer as initiator, refuses a request naming an option its build lacks or more options than its `max_options`, a WRITE direction in a build without Write, and a `pq_required` that differs from its PQRequired bit (06-design.md D-F1-6).  F3's responder refuses, at `pqt_hs_resp_init`, a `refuse_when_full` that differs from its RefuseWhenFull bit.  So a trace of either states the build it runs under, in `setup.build.features` (and, for an initiator, `setup.build.max_options`), and runs only against a build of the part that has exactly those.  Every other trace runs against any build of its part: the request decision takes its build as an argument, and no other part consults its own.

`tools/validate-traces.py --builds` lists the builds the corpus needs and the traces each runs.  At present F1 as initiator needs four: one without PQRequired, one with it, a reduced one that shows the refusal of an option, or of a direction, the build lacks, and one whose `max_options` is 2.  F3's responder needs two, without RefuseWhenFull and with it.  The validator checks every build against the constraints of 04-product-line.md; checks that a `pq_endpoint` or `hs_responder` trace's build has PQ, since F4 and F3 exist only in such a build; and checks that an `hs_responder` trace's `refuse_when_full` agrees with its build, since initialization is not a step a trace can show.

## Matching

For each step, the part's actual outputs are compared with the step's `out`:

- **An action list** (subjects whose step emits actions) matches if it has the same length, the same `action` kinds in the same order, and each action matches.
- **An object** (function subjects) matches if each field it names matches.  When the call returns `OK`, an `accept` trace names every field of one of the alternatives the subject table below gives for that output: a `hs_responder` `handle` step names both `dest` and `packet`, or `refused` alone.  A `reject` trace may name fewer, never none, since it forbids every output that matches the fields it names.  When the call returns any other status, the output is empty: `{}`, or `[]` for an action list.
- **A field that the trace omits inside an output is unconstrained.**  A trace that names `"dest"` and `"packet": {"op": "ERROR", "code": 5}` constrains the destination, the opcode, and the code, and says nothing about the message text.  This is a rule about expected outputs.  An input field that a trace omits from `setup`, `facts`, or `build` is 0, as in a zero-initialized C record, and an input field the subject does not have is an error.
- Numbers match numbers exactly.  Names of enumerators are written without their prefix: `"COMPLETED"`, not `PQT_OUTCOME_COMPLETED`.

## Subjects

| Subject | Part | Drives | Step input | Step output |
|---|---|---|---|---|
| `decode` | F2 | `pqt_decode` | `datagram`, `limits` | object: `error`, `packet` |
| `encode` | F2 | `pqt_encode` | `packet` | object: `datagram` |
| `endpoint` | F1 | `pqt_tid_check`, then `pqt_xfer_step`; for a responder, `pqt_request_decide` then `pqt_xfer_start_responder` | an event | action list |
| `request_decide` | F1 | `pqt_request_decide` | `packet`, `facts` | object: the decision |
| `oack_check` | F1 | `pqt_oack_check` | `request`, `oack` | object: `verdict`, `agreed` |
| `hs_initiator` | F3 | `pqt_hs_start`, `pqt_hs_step` | an event | action list |
| `hs_responder` | F3 | `pqt_hs_resp_handle`, `pqt_hs_resp_lookup`, `pqt_hs_resp_expire`, `pqt_hs_resp_transfer_keys` | an operation | object |
| `integrity` | F4 | `pqt_integ_wrap`, `pqt_integ_unwrap`, `pqt_integ_note_malformed` | an operation | object |
| `pq_endpoint` | F4 | F1 composed with F4, as the driver loop of [`../icd/07-c-api.md`](../icd/07-c-api.md) §8 composes them | an event, as `endpoint` | action list, as `endpoint`, with each packet as it goes on the wire |
| `acceptance` | F5 | `pqt_accept_begin`, `_absorb`, `_finish` | an image and how to split it | object: the result |
| `bcr` | F6 | `pqt_bcr_encode`, `pqt_bcr_decode` | a record or octets | object |
| `boot_select` | F6 | `pqt_boot_select` | `copy0`, `copy1` | object: the decision |
| `update_agent` | F6 | `pqt_update_step` | an event | action list |

### `endpoint`

The view of one transfer that a driver has: datagrams arrive from named endpoints and go through the TID check before the machine sees them.  For a datagram from a foreign TID, the step's output is the TID check's reply, and the machine is not called.

`setup`:

| Field | Meaning |
|---|---|
| `config` | the `pqt_xfer_config`: `role` (`INITIATOR` or `RESPONDER`), `direction` (`READ` or `WRITE`), `pq_required`, `retransmit_max`, `blksize_max`, `tsize_max`, `rto_initial_ms`, `rto_min_ms`, `rto_max_ms`, `dally_ms` |
| `build` | the endpoint's own build, required for both roles (see "Builds", below).  For a responder it is also the `pqt_build_params` given to the request decision; for an initiator only `features` and `max_options` matter, and D-F1-6's build conditions are judged against them, so an initiator's build must state both.  Its fields: `features` (a list of feature names: `BLKSIZE`, `TSIZE`, `TIMEOUT`, `PQ`, `PQ_REQUIRED`, `WRITE`, `UPDATE_AGENT`, `REFUSE_WHEN_FULL`), `blksize_max`, `max_options`, `tsize_max`, `timeout_min_s`, `timeout_max_s`, `retransmit_max`, `auth_failure_max`, `session_table_max` |

Events (`in`), each with `"event"` and `"now_ms"`:

| `event` | Other fields | Meaning |
|---|---|---|
| `START` | `server`, `request` | `pqt_xfer_start_initiator`, which refuses it for a responder (D-F1-6) |
| `REQUEST` | `source`, `packet`, `facts` | responder: the request arrives at port 69.  If the decision is REFUSE, the output is `SEND(ERROR)` to `source`, and the trace ends.  If PROCEED, the machine starts with `peer` = `source`, and the output is its start actions |
| `PACKET` | `source`, `packet` | a datagram that decoded |
| `MALFORMED` | `source`, `decode_error` | a datagram that did not decode |
| `TIMER` | `generation` | the timer with that generation expired |
| `DATA_READY` | `block`, `data` | the driver supplies block `block` |
| `SOURCE_ERROR`, `SINK_ERROR`, `CANCEL` | `error_code` | as `pqt_transfer.h` says |

Actions (`out`), each with `"action"`:

| `action` | Fields |
|---|---|
| `SEND` | `dest`, `packet` |
| `SET_TIMER` | `ms`, `generation` |
| `CANCEL_TIMER` | none |
| `BIND_PEER` | `dest` |
| `NEGOTIATED` | `agreed` |
| `REQUEST_DATA` | `block` |
| `DELIVER` | `block`, `data` |
| `DONE` | `outcome` (`COMPLETED`, `ABORTED`, `ABANDONED`), `error_code` |

`facts` has the fields of `pqt_request_facts`.  `agreed` has the fields of `pqt_agreed`, with `accepted` as a list of option names (`["blksize", "tsize", "pq"]`), compared as a set, and `session_id` and `xfer_nonce` as values (below).

### `pq_endpoint`

An authenticated transfer at one endpoint: an F1 machine with F4 between it and the network, driven exactly as the loop of [`../icd/07-c-api.md`](../icd/07-c-api.md) §8 drives them.  It witnesses the criteria about F4 composed with F1 (PQT-SC-205.4, PQT-SC-403.1, PQT-SC-404.2, PQT-SC-405.1, PQT-SC-407.1).

`setup` is the `endpoint` setup and two more fields:

| Field | Meaning |
|---|---|
| `keys` | `data_key` and `ack_key`: the transfer's keys, the values F3 would derive for this request and these agreed values (normally symbols) |
| `auth_failure_max` | F4's failure limit (PQT-PAR-07) |

Events and actions are those of `endpoint`.  A `PACKET` carries the datagram as it arrived, decoded, so in an authenticated transfer it is normally an ADATA or AACK.  A `SEND` carries the packet as it goes on the wire, after `pqt_integ_wrap`, so the machine's DATA and ACK appear as ADATA and AACK with their tags.

F4 is keyed when a step's actions include `NEGOTIATED` with `pq` 1 (initiator), or when the request decision is PROCEED with `pq` 1 (responder).  Every `SEND` from then on is wrapped, a later one in the same step included.  Until F4 is keyed, and throughout a transfer whose `pq` is 0, the subject behaves exactly as `endpoint`.  Once it is keyed, a datagram from the bound peer goes to F4 first, and a `MALFORMED` one goes to `pqt_integ_note_malformed`:

| F4's verdict | F1 receives | The step's output |
|---|---|---|
| PASS | `PACKET` with the packet inside: DATA for ADATA, ACK for AACK, any other packet unchanged | F1's actions |
| DROP | nothing | the empty list |
| ABORT | `CANCEL` with `error_code` 2 | F1's actions for it |

The TID check comes before F4, as in `endpoint`: a datagram from a foreign TID gets ERROR 5 and reaches neither F4 nor F1.  After ABORT, F4 accepts no further call, so the ERROR 2 that F1 sends for the `CANCEL` goes out unwrapped, as §8 says.  In `DALLY`, F1 sends none: the transfer has already succeeded, and it ends completed with code 2 (PQT-SC-404.2).

### The other subjects

| Subject | `setup` | Step `in` | Step `out` |
|---|---|---|---|
| `decode` | none | `datagram`; `limits`: `max_payload`, `max_options`, `pq_enabled` | `error` (a `pqt_decode_error` name: `OK`, `DUPLICATE_OPTION`, ...); `packet` when `OK` |
| `encode` | none | `packet` | `datagram` |
| `request_decide` | `build` | `packet`; `facts` | `verdict` (`PROCEED`, `REFUSE`); for `PROCEED`, `send_oack` and `agreed`; for `REFUSE`, `error_code` |
| `oack_check` | `config` | `request`; `oack` | `verdict` (`ACCEPT`, `REJECT`); `agreed` when `ACCEPT` |
| `hs_initiator` | `config`: `retransmit_max`, `auth_failure_max`, `rto_initial_ms`, `rto_max_ms`; `anchors`: `server_kem_pk`, `vendor_sig_vk` | an event: `START` (`server`, `kem_entropy`, `nonce`), `PACKET`, `MALFORMED`, `TIMER`, `CANCEL`, each with `now_ms`; or `{"op": "keys", "request", "agreed"}` | for events, an action list of `SEND`, `SET_TIMER`, `CANCEL_TIMER`, `ESTABLISHED` (`session_id`), `FAILED` (`outcome`, `error_code`); for `keys`, an object `data_key`, `ack_key` |
| `hs_responder` | `build`: `features`, F3's own build, which has PQ; `config`: `table_max`, `session_lifetime_ms`, and optionally `refuse_when_full` (0 or 1; 0, evicting, when omitted), which must be 1 exactly when `build.features` has `REFUSE_WHEN_FULL`, since `pqt_hs_resp_init` refuses any other (PQT-REQ-235); `server_sk` and `server_pk`, both required | `{"op": "handle", "now_ms", "source", "packet"}`; `{"op": "lookup", "now_ms", "sid"}`; `{"op": "expire", "now_ms"}`; `{"op": "keys", "now_ms", "sid", "request", "agreed"}` | `handle`: `dest`, `packet`; or, for a KEMINIT refused at a full table, exactly `{"refused": true}`.  `lookup`: `live`.  `expire`: `wiped`, the number of entries it wiped.  `keys`: `data_key`, `ack_key` |
| `integrity` | `keys`: `data_key`, `ack_key`; `auth_failure_max` | `{"op": "wrap", "packet"}`; `{"op": "unwrap", "packet"}`; `{"op": "malformed"}` | `wrap`: `packet`.  `unwrap`: `verdict` (`PASS`, `DROP`, `ABORT`), `packet` when `PASS`.  `malformed`: `verdict` |
| `acceptance` | `anchors`; `device`: `device_class`, `active_version`, `rollback_floor`, `image_max` | `image`; `split`; `transfer_completed` | `verdict` (`ACCEPT`, or a `PQT_REJ_*` name such as `ROLLBACK`); `header_valid`; `header` when `header_valid` is 1 |
| `bcr` | none | `{"op": "encode", "record"}`; `{"op": "decode", "octets"}` | `encode`: `octets`.  `decode`: `valid`, `record` |
| `boot_select` | none | `copy0`, `copy1` | `boot_slot` (0, 1, or `"NONE"`); `write_first`; `write_copy` and `record` when `write_first` is 1 |
| `update_agent` | `config`: `slot_capacity`, `trial_boots` | an event, below | an action list, below |

**Images** (subject `acceptance`).  An image is an object with `header`, `payload`, and `signature`, and optionally `extra` (octets appended after the signature) or `truncate` (keep only the first `n` octets of the whole).  `header` has the fields of D-F5-1: `magic` (ASCII, normally `"PQFW"`), `format`, `suite`, `reserved`, `device_class` (ASCII, zero-padded to 16), `version`, `security_epoch`, `payload_len`, and `digest`.  Within the step, the reserved names `HEADER` and `PAYLOAD` stand for that image's 68 header octets and its payload, so a correctly made image has `digest` `{"sym": "D"}` with `"D": {"term": "H(PAYLOAD)"}` and `signature` `{"sym": "S"}` with `"S": {"term": "SIG(vendor_sk, \"PQT-v1 firmware\", HEADER)"}`.  The term `FWHEADER("class", version, epoch, payload_len, digest)` is the 68 octets of a well-formed header with those fields, for writing a signature over a header other than the one the image carries.  `split` is a list of chunk lengths summing to the image's length, or `"whole"`, or `"octets"` (one octet per chunk).

**Boot control records** (subjects `bcr`, `boot_select`, `update_agent`).  A record is an object with `seq`, `active_slot`, `pending_slot` (0, 1, or `"NONE"`), `trials_left`, `slot_version` (two integers), `slot_epoch` (two), `slot_valid` (two), and `rollback_floor`.  Where a stored copy is expected, a trace writes `"hex:..."` for exact octets, `{"record": {...}}` for that record's correct encoding, or `{"record": {...}, "corrupt": true}` for that encoding with its check field wrong.  Where a record is expected (the `record` of a `WRITE_BCR` action, of `boot_select`'s output, or of `bcr`'s `decode`), a trace writes the record object itself, and a field it omits is unconstrained.

**Update agent events and actions.**

| `event` | Fields | | `action` | Fields |
|---|---|---|---|---|
| `START` | `copy0`, `copy1`, `booted_slot` | | `WRITE_BCR` | `write_copy`, `record` |
| `HEALTH_OK` | none | | `ERASE_SLOT` | `slot` |
| `INSTALL_BEGIN` | `image_len` | | `WRITE_SLOT` | `slot`, `offset`, `data` |
| `CHUNK` | `offset`, `data` | | `READBACK` | `slot`, `length` |
| `INSTALL_END` | `outcome` | | `REBOOT` | none |
| `VERDICT` | `verdict`, `header` | | `REPORT` | `status`, `reason` |
| `STORAGE_DONE` | `storage_ok` | | | |
| `CANCEL` | none | | | |

### Packets

A packet is an object whose `op` names the opcode, with the fields that opcode has:

| `op` | Fields |
|---|---|
| `RRQ`, `WRQ` | `filename`, `mode`, `options` |
| `DATA` | `block`, `payload` |
| `ACK` | `block` |
| `ERROR` | `code`, `message` |
| `OACK` | `options` |
| `KEMINIT` | `version`, `suite`, `nonce`, `ct` |
| `KEMREPLY` | `version`, `suite`, `sid`, `confirm` |
| `ADATA` | `block`, `payload`, `tag` |
| `AACK` | `block`, `tag` |

`filename`, `mode`, and `message` are ASCII strings.  `options` is a list of `[name, value]` pairs, in wire order.  A name is an ASCII string.  A value is an ASCII string, or a symbol value (`{"sym": "name"}`) whose octets are ASCII text, for an option whose text depends on a symbolic octet string: `["pqsid", {"sym": "sid_hex"}]` with `"sid_hex": {"term": "HEX(sid)"}`.  The other octet-string fields are values.

### Values

An octet string is written one of three ways:

| Form | Meaning |
|---|---|
| `"hex:0a1b..."` | exactly these octets |
| `{"len": n}` | `n` octets whose content the trace does not constrain |
| `{"sym": "name"}` or `{"sym": "name", "len": n}` | the octets the symbol `name` stands for |

A `datagram` is always `"hex:..."`.

## Symbolic values

Keys, nonces, ciphertexts, tags, and signatures are written as symbols, not octets.  This keeps the corpus independent of any one implementation of the crypto provider, and it is how a formal model of a part, which treats cryptography as ideal functions, reads them.  Each symbol is defined once, in `symbols`, in one of two ways:

| Definition | Meaning |
|---|---|
| `{"fresh": "description", "len": n}` | an octet string of length `n` that equals no other symbol and no term built from others: fresh randomness, or a key nobody else has |
| `{"term": "..."}` | the value of a term over other symbols |

The term language:

| Term | Value |
|---|---|
| a symbol's name | that symbol's value |
| `"text"` | the ASCII octets of `text` |
| `be16(n)`, `be32(n)`, `u8(n)` | the integer `n` in 2, 4, or 1 octets |
| `CAT(t1, ..., tn)` | the concatenation |
| `LP(t)` | `be16(len t) ‖ t` |
| `TRUNC(n, t)` | the first `n` octets of `t` |
| `HEX(t)` | `t` as lowercase hexadecimal ASCII text |
| `H(t1, ..., tn)` | the hash of the concatenation |
| `KDF(k, "label", t1, ..., tn)` | key derivation; no context terms means the empty context |
| `MAC(k, t1, ..., tn)` | the MAC of the concatenation under `k` |
| `PK(sk)` | the public key of secret key `sk` |
| `KEM_CT(pk, e)`, `KEM_SS(pk, e)` | the ciphertext and shared secret of encapsulating to `pk` with entropy `e` |
| `KEM_DEC(sk, c)` | decapsulation of `c` under `sk` |
| `SIG(sk, t1, ..., tn)` | a signature by `sk` over the concatenation |

Two values are equal exactly when their terms are equal after both are normalized: every symbol is replaced by its definition; every subterm of the form `KEM_DEC(sk, KEM_CT(PK(sk), e))` is replaced by `KEM_SS(PK(sk), e)`; concatenation is flattened, so that `CAT` is associative and the operands of `H`, `MAC`, `SIG`, and a `KDF`'s context are one concatenation, `H(a, b)` being `H(CAT(a, b))`; and the constructors that need no key (`"text"`, `be16`, `be32`, `u8`, `LP`, `TRUNC`, `HEX`, `FWHEADER`) are evaluated wherever their arguments are octets.  A symbol of known length counts as octets for this purpose, so `LP(X)` equals `CAT(be16(n), X)` for an `X` of length `n`.  `PK(sk)` has the length of the kind of key it stands for, which the symbol defined by it gives with `len`.  `HEADER` and `PAYLOAD` are octets only within the step that names them, so a symbol whose term uses either is evaluated afresh in each step that uses it.  A signature `s` verifies under public key `PK(sk)` over message `m` exactly when `s` equals `SIG(sk, m)`.  A tag `t` verifies under key `k` over message `m` exactly when `t` equals `MAC(k, m)`.  Nothing else is equal to anything else: this is the Dolev-Yao reading of the primitives, and it is the assumption the PQ layer's argument rests on ([`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-01).

A trace that needs concrete octets for a crypto value cannot be written in this version of the corpus.  Concrete vectors for a reference instantiation of the provider are future work.

## Data in transfers

`payload` and `data` are values.  Most F1 traces constrain only length, as `{"len": 512}`, because the machine passes data through without looking at it.  Where content matters, a trace uses `"hex:..."`.

## Conventions every trace follows

- Every number is an integer, written without a fraction or an exponent, and every flag is 0 or 1.  JSON `true` appears in two places only, a stored copy's `"corrupt"` and `hs_responder`'s `"refused"`, and `false` in none: a boolean is never read as an integer.
- `now_ms` starts at 0 and advances modulo 2³²: each step's `now_ms` is below 2³², and less than 2³¹ after the step before it, modulo 2³².  A trace may so carry the 32-bit clock past 2³² − 1 and on through 0, as a long-running part's clock does; every part already does its time arithmetic modulo 2³².
- Timer generations start at 1 and increase by one with each `SET_TIMER`, as [`../icd/06-design.md`](../icd/06-design.md) D-F1-3 says; a trace's `TIMER` events name the generation of the timer that fired.
- Endpoint names are `device`, `server` (port 69), `server_tid` (the server's transfer port), `device2` and `intruder` (other hosts), and `server_tid2` (a second server port), with the addresses of the documentation ranges of RFC 5737.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
