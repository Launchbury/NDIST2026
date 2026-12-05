# Requirements — TFTP Server Finite State Machine

**Status**: Draft  
**Version**: 0.1.0  
**Date**: 2026-02-14  
**Project**: Cryptol MCP Agent (HOARDE)  
**Source Protocol**: RFC 1350 (TFTP Revision 2, July 1992)  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

## Introduction

This document captures behavioral requirements for a TFTP server state machine and formalizes them in a Cryptol model suitable for random testing and theorem proving.  The requirements are extracted from RFC 1350 and expressed using NINJA-style structured requirements, scenarios, and verification evidence.

## RFC Behavioral Extraction

Normative server-side behaviors used here:

- Transfer setup is lock-step with one outstanding packet at a time (`Section 2`).
- For a read request (RRQ), server sends DATA with block number 1 (`Section 5`, `Section 6`).
- For a write request (WRQ), server replies with ACK block 0 and then receives DATA block 1 (`Section 5`, packet formats in `Section 5`).
- Receiver acknowledgments drive progression by block number (`Section 2`, `Section 6`).
- Duplicate packets may occur and must not corrupt progress under retransmission (`Section 2`).
- Unknown transfer identifier (unexpected UDP source port) causes an ERROR packet and does not imply transfer completion (`Section 4`).
- Retransmission is timeout-driven (`Section 2`).  This specification introduces a bounded retry assumption for implementability.
- Transfer terminates after final block exchange (`Section 2`, `Section 6`).

Primary source: https://www.rfc-editor.org/rfc/rfc1350.txt

## Modeling Scope and Assumptions

- The model is an abstract FSM over protocol events, not a full UDP packet parser.
- Block numbers are modeled as 4-bit values for finite-state tractability in proofs.
- Retry counter is 2-bit, with `maxRetries = 3` as an implementation bound (assumption, not mandated numerically by RFC 1350).
- Option extension RFCs (RFC 2347/2348/2349) are out of scope.

## Finite State Machine Encoding

Implementation artifact: `cryptol-specs/Protocol/TFTP/ServerFSM.cry`.

### State Encoding

`State = (Phase, Mode, Block, Retries)` where:

- `Phase ∈ {Idle, WaitAck, WaitData, Done, Error}`
- `Mode ∈ {None, Read, Write}`
- `Block`: current expected/next block index
- `Retries`: timeout retry count

### Event Encoding

`Event ∈ {RRQ, WRQ, AckExpected, AckDuplicate, DataExpected, DataDuplicate, Timeout, BadTID, Complete}`.

### Action Encoding

`Action ∈ {NoOp, SendData, SendAck, Resend, SendError, Complete}`.

## Functional Requirements (Behavioral)

### SL-REQ-TFTP-001: RRQ Bootstrap Behavior

**Status**: Draft  
**Context**: A server receiving RRQ must start read transfer at block 1.  

**Scenario SL-SC-TFTP-001.1**

- **Pre**: `state.phase = Idle`
- **Steps**:
  1. Receive `RRQ`
  2. Emit first response packet
- **Post**: `state.phase = WaitAck`, `mode = Read`, `block = 1`
- **Observable**: `action = SendData`

**Cryptol Property**: `prop_req_tftp_001_rrq_bootstrap`

### SL-REQ-TFTP-002: WRQ Bootstrap Behavior

**Status**: Draft  
**Context**: A server receiving WRQ acknowledges block 0 and waits for DATA block 1.  

**Scenario SL-SC-TFTP-002.1**

- **Pre**: `state.phase = Idle`
- **Steps**:
  1. Receive `WRQ`
  2. Emit initial acknowledgment
- **Post**: `state.phase = WaitData`, `mode = Write`, `block = 1`
- **Observable**: `action = SendAck`

**Cryptol Property**: `prop_req_tftp_002_wrq_bootstrap`

### SL-REQ-TFTP-003: Read-Path ACK Progression

**Status**: Draft  
**Context**: Expected ACK advances read transfer by exactly one block.  

**Scenario SL-SC-TFTP-003.1**

- **Pre**: `state.phase = WaitAck`, `mode = Read`
- **Steps**:
  1. Receive `AckExpected`
- **Post**: `block' = block + 1`, `retries' = 0`
- **Observable**: `action = SendData`

**Cryptol Property**: `prop_req_tftp_003_read_ack_advances`

### SL-REQ-TFTP-004: Write-Path DATA Progression

**Status**: Draft  
**Context**: Expected DATA advances write transfer by exactly one block.  

**Scenario SL-SC-TFTP-004.1**

- **Pre**: `state.phase = WaitData`, `mode = Write`
- **Steps**:
  1. Receive `DataExpected`
- **Post**: `block' = block + 1`, `retries' = 0`
- **Observable**: `action = SendAck`

**Cryptol Property**: `prop_req_tftp_004_write_data_advances`

### SL-REQ-TFTP-005: Duplicate Packet Idempotence

**Status**: Draft  
**Context**: Duplicate packets do not advance protocol state and trigger retransmission behavior.  

**Scenario SL-SC-TFTP-005.1**

- **Pre**: `state.phase = WaitAck`, `mode = Read`
- **Steps**:
  1. Receive `AckDuplicate`
- **Post**: State unchanged
- **Observable**: `action = Resend`

**Scenario SL-SC-TFTP-005.2**

- **Pre**: `state.phase = WaitData`, `mode = Write`
- **Steps**:
  1. Receive `DataDuplicate`
- **Post**: State unchanged
- **Observable**: `action = Resend`

**Cryptol Properties**: `prop_req_tftp_005_read_duplicate_idempotent`, `prop_req_tftp_005_write_duplicate_idempotent`

### SL-REQ-TFTP-006: Unknown Transfer Identifier Handling

**Status**: Draft  
**Context**: Packets from an unexpected source port must trigger ERROR without advancing or terminating the active transfer.  

**Scenario SL-SC-TFTP-006.1**

- **Pre**: Active transfer (`phase ∈ {WaitAck, WaitData}`)
- **Steps**:
  1. Receive `BadTID`
- **Post**: State unchanged
- **Observable**: `action = SendError`

**Cryptol Properties**: `prop_req_tftp_006_bad_tid_nonfatal_read`, `prop_req_tftp_006_bad_tid_nonfatal_write`

### SL-REQ-TFTP-007: Timeout and Retransmission

**Status**: Draft  
**Context**: Timeouts trigger retransmission.  Implementation bound aborts after retry budget exhaustion.

**Scenario SL-SC-TFTP-007.1**

- **Pre**: Active transfer, `retries < maxRetries`
- **Steps**:
  1. Receive `Timeout`
- **Post**: `retries' = retries + 1`
- **Observable**: `action = Resend`

**Scenario SL-SC-TFTP-007.2**

- **Pre**: Active transfer, `retries = maxRetries`
- **Steps**:
  1. Receive `Timeout`
- **Post**: `phase' = Error`
- **Observable**: `action = SendError`

**Cryptol Properties**: `prop_req_tftp_007_timeout_retry_read`, `prop_req_tftp_007_timeout_retry_write`, `prop_req_tftp_007_timeout_abort_read`, `prop_req_tftp_007_timeout_abort_write`

### SL-REQ-TFTP-008: Completion Transition

**Status**: Draft  
**Context**: Successful final block exchange transitions transfer to terminal done state.  

**Scenario SL-SC-TFTP-008.1**

- **Pre**: Active transfer
- **Steps**:
  1. Receive `Complete`
- **Post**: `phase' = Done`
- **Observable**: `action = Complete`

**Cryptol Properties**: `prop_req_tftp_008_completion_read`, `prop_req_tftp_008_completion_write`

## Verification Evidence

Verification is performed directly against `cryptol-specs/Protocol/TFTP/ServerFSM.cry` using:

- Random testing (`:check` equivalent via MCP `cryptol_check`)
- SMT proof (`:prove` via MCP `cryptol_prove`)

Evidence generated on 2026-02-14:

- All requirement properties pass random testing (`num_tests = 100`)
- All requirement properties are proved with Z3
