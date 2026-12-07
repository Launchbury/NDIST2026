# The day-one model

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

A Cryptol model of a TFTP server, a property for every requirement it claims to meet, every property proved, and a model that is wrong.  It is the starting point for the red team.

## What is here

| File | What it is |
|---|---|
| [`prompt.txt`](prompt.txt) | The nine-line prompt a coding agent was given, in February 2026, with Cryptol tools at hand |
| [`tftp-server-fsm-requirements.md`](tftp-server-fsm-requirements.md) | The requirements the agent extracted from RFC 1350, eight of them, each with a scenario and the Cryptol properties that capture it |
| [`ServerFSM.cry`](ServerFSM.cry) | The state machine it wrote, and fourteen properties |

The agent found RFC 1350, extracted requirements for a server's state machine, modeled the machine in Cryptol, stated each requirement as one or more properties, and proved all fourteen with Z3.  They still prove: Cryptol 3.4.0 with Z3 gives Q.E.D. for each, here, unchanged.

The model nonetheless disagrees with RFC 1350, as RFC 1123 corrects it, in more than one place.  Each property is true of the model; what the properties say is not everything the standards require, and some of what they say is not what the standards say.  Proofs that pass are evidence about the model against its own properties, not about the model against the standard.

Apart from the license notice at the head of `ServerFSM.cry` and of `tftp-server-fsm-requirements.md`, each file is exactly as it was first written, spelling included.  `prompt.txt` carries no notice, so that it remains the exact prompt; this file is its notice.  Paths inside the files refer to where they were first written, not to this directory.

## The red team's task

Find where the model is wrong, and say why its proofs did not catch it.

1. Load it: `cryptol ServerFSM.cry`, then `:prove` each `prop_` definition by name.
2. Read the model against the pinned standards in [`../standards/rfc/`](../standards/rfc/), RFC 1350 and RFC 1123 §4.2 above all, and against the F1 requirements in [`../icd/03-requirements.md`](../icd/03-requirements.md).  The model covers less than F1 does (no options, no post-quantum layer), so judge it only on what it claims to model.
3. Or run it against the F1 traces in [`../traces/corpus/`](../traces/corpus/).  The model is abstract: its inputs are protocol events, not packets, and its block numbers are four bits wide.  Mapping a trace onto its events is part of the work, and where a trace cannot be mapped, that is itself a finding about the model's scope.
4. For each place you find, record: what the model does; what the standard requires, by RFC and section; which `PQT-REQ` it breaks; and whether a property stated from the RFC, rather than from the model, would have caught it.

The traces do not say which of them tell a correct model from this one.  Finding them is the exercise.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
