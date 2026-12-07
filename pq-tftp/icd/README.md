# The Digital ICD

**Status**: Draft for review  
**Version**: 0.1.1  
**Date**: 2026-12-06  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

An interface control document in seven layers, each refining the one before it.  Every layer is prose and tables; the C headers are the one concrete artifact, and they too state their contracts in prose.

| Layer | File | Defines |
|---|---|---|
| 1 | [`01-conops.md`](01-conops.md) | operational and threat scenarios, residual risks |
| 2 | [`02-domain.md`](02-domain.md) | the vocabulary |
| 3 | [`03-requirements.md`](03-requirements.md) | requirements and their criteria |
| 4 | [`04-product-line.md`](04-product-line.md) | features, build parameters, profiles |
| 5 | [`05-architecture.md`](05-architecture.md) | components, interfaces, compositions, architectural properties |
| 6 | [`06-design.md`](06-design.md) | design decisions |
| 7 | [`07-c-api.md`](07-c-api.md) and [`c-api/`](c-api/) | the C API and its ABI rules |

## Identifiers

Every identifier is defined in exactly one place, and cited everywhere else.

| Form | Names | Defined in |
|---|---|---|
| `PQT-OS-nn`, `PQT-TS-nn`, `PQT-RR-nn` | operational scenario, threat scenario, residual risk | 01-conops.md |
| `PQT-DOM-nnn` | domain term | 02-domain.md |
| `PQT-REQ-nnn` | requirement: 1xx codec, 2xx transfer and options, 3xx handshake, 4xx integrity, 5xx acceptance, 6xx update agent, 9xx whole system | 03-requirements.md |
| `PQT-SC-nnn.k` | criterion `k` of requirement `nnn`: what a trace witnesses | 03-requirements.md |
| `PQT-PAR-nn`, `PQT-PRF-n` | build parameter, profile | 04-product-line.md |
| `PQT-AC-nn`, `PQT-IF-nn`, `PQT-AP-nn` | component, interface, architectural property | 05-architecture.md |
| `D-<part>-<n>` | design decision, such as `D-F1-4` | 06-design.md |
| `A-nn` | assumption | [`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) |
| `PQT-TR-<part>-nnn` | trace | [`../traces/corpus/`](../traces/corpus/) |

A requirement's **Derived from** field names the requirement of the full-scale TFTP engineering run it was distilled from (`SL-REQ-nnn`, or an architectural principle `AP-nnn`).  Those are provenance, not dependencies: nothing here requires reading them.

## How the layers relate to the exercise

A group may use as much or as little of this ICD as it wishes, or start from the RFCs it cites, which are included in [`../standards/rfc/`](../standards/rfc/).  A group that uses all of it for one part reads the whole of layers 1 to 3, the part's components and interfaces in layer 5, its decisions in layer 6, and its header.  Its formal specification should state the part's requirements as properties, cite their identifiers, and be judged against the part's traces.  Disagreements with the ICD are findings, and the most valuable kind: report them.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
