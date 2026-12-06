# NDIST 2026: a post-quantum-authenticated TFTP firmware updater

**Status**: Draft for review  
**Version**: 0.1.1  
**Date**: 2026-12-06  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**Design**: Digital ICD, C API, and trace corpus for the NDIST 2026 workshop exercise  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](LICENSE)  

---

## What this is

The starting point for the exercise at the NDIST 2026 workshop: a small but real system, specified precisely enough that groups using different formal methods tools, and different programming languages, can each take one part of it and produce work that fits together.

The system is a firmware updater.  A device pulls a signed firmware image from an update server over TFTP (RFC 1350, with the corrections of RFC 1123 and the options of RFC 2347 to 2349), authenticates the server with a post-quantum key encapsulation, checks a MAC on every block, verifies the vendor's post-quantum signature on the image, and installs it in an A/B slot scheme that survives power loss and reverts an image that fails to boot.

It is divided into six parts, each small enough for a group to specify in a workshop session:

| Part | What it is | Natural tools |
|---|---|---|
| F1 | The transfer state machine: RFC 1350 with RFC 1123's corrections, option negotiation, the TID check | TLA+, P, Alloy, Event-B, Lean |
| F2 | The packet and option codec | Cryptol, Dafny, SPARK, EverParse |
| F3 | The post-quantum session handshake and its binding to each transfer | Tamarin, ProVerif, CryptoVerif, EasyCrypt |
| F4 | The per-block integrity layer, which conservatively extends F1 | Cryptol and SAW, F*, Lean |
| F5 | The firmware acceptance policy: signature, device, version, anti-rollback | Alloy, Dafny, Lean, Isabelle |
| F6 | The update agent and boot selection: A/B slots, trial boots, power-loss safety | TLA+, Isabelle, SPARK |

## How much of the ICD to use

You are welcome to use as much or as little of the Digital ICD as you wish.  You can start from the IETF RFCs alone, which are included in [`standards/rfc/`](standards/rfc/), or from any subset of the ICD, and bring in more of it whenever you like.  Nothing in the exercise requires reading the whole ICD.

The RFCs specify TFTP itself, which is most of parts F1 and F2.  Parts F3 to F6, and F2's post-quantum packets, are this design's own; no included RFC covers them, so for those parts the ICD is the source.  Each requirement in [`03-requirements.md`](icd/03-requirements.md) states its origin, so you can tell which ones an RFC requires and which ones this design decided.

Where the RFCs leave a choice open, the traces follow the decision recorded in [`06-design.md`](icd/06-design.md), so a specification written from the RFCs alone may disagree with a trace there.  Report such a disagreement: it is a finding.

## What is here

| Path | Contents |
|---|---|
| [`icd/`](icd/) | The Digital ICD: seven layers, from concept of operations to C API |
| [`icd/rendered/`](icd/rendered/) | The whole ICD as one document, [`pqtftp-icd.pdf`](icd/rendered/pqtftp-icd.pdf) and [`pqtftp-icd.html`](icd/rendered/pqtftp-icd.html), rendered from the files in `icd/` |
| [`icd/c-api/include/pqtftp/`](icd/c-api/include/pqtftp/) | The C headers every part implements, one per part |
| [`icd/c-api/skeleton/`](icd/c-api/skeleton/) | A stub of every function, each returning `PQT_E_UNSUPPORTED`, to link against |
| [`traces/`](traces/) | The trace corpus: inputs and the exact outputs a conforming part produces |
| [`standards/`](standards/) | The RFCs the ICD cites, pinned, with provenance and errata |
| [`tools/`](tools/) | `check-c-api.sh` (the headers compile and link in C, Ada, and Rust, warning-free under clang `-Weverything` and its static analyzer), `validate-traces.py` (the corpus is well formed), `check-docs.py` (the documents follow their conventions and carry their notices), `render/` (renders the ICD), and `metrics.py` |
| [`ASSUMPTIONS.md`](ASSUMPTIONS.md) | What every claim in the ICD depends on |
| [`day-one/`](day-one/) | The day-one model: a Cryptol model of a TFTP server, every property proved, and wrong.  The red team's starting point |
| [`LICENSE`](LICENSE) | The Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License |

## The Digital ICD

If you read all of it, read it in order the first time; afterward, read the layer you need.  To read it as one document, with a table of contents, the assumptions, and the C headers as appendices, open [`icd/rendered/pqtftp-icd.pdf`](icd/rendered/pqtftp-icd.pdf) or its HTML twin.

| Layer | File | Says |
|---|---|---|
| 1 | [`01-conops.md`](icd/01-conops.md) | who uses the system, for what, against which adversary, and what it does not protect |
| 2 | [`02-domain.md`](icd/02-domain.md) | the vocabulary, defined once |
| 3 | [`03-requirements.md`](icd/03-requirements.md) | every obligation, with an identifier, a source, and criteria (`PQT-REQ-nnn`, `PQT-SC-nnn.k`) |
| 4 | [`04-product-line.md`](icd/04-product-line.md) | the features, build parameters, and profiles |
| 5 | [`05-architecture.md`](icd/05-architecture.md) | the parts, their interfaces, the device and server compositions |
| 6 | [`06-design.md`](icd/06-design.md) | every design decision, exactly enough to give each trace one meaning (`D-F1-1` and so on) |
| 7 | [`07-c-api.md`](icd/07-c-api.md) | the ABI rules that let parts in different languages compose |

The ICD is prose and tables throughout.  It contains no formal specification of any part, deliberately: writing one is the exercise.

Every requirement says where it comes from: a section of an RFC, or a decision of this design, marked as such.  The TFTP requirements are distilled from a full-scale engineering run of RFC 1350 and RFC 959 by Sigil Logic's HOARDE agent, and each cites the requirement it was derived from there.

## Working on a part

1. Choose where to start: the RFCs in [`standards/rfc/`](standards/rfc/), or as much of the ICD as you like.  Reading all of it for one part means layers 1 to 3 for the whole system, then your part's sections of layers 5 to 7 and its header.
2. Specify the part in your tool, tracing each property you state to the source it captures, a `PQT-REQ` or `PQT-SC` identifier or a section of an RFC, and each assumption you make to [`ASSUMPTIONS.md`](ASSUMPTIONS.md) or to something you found missing.
3. Judge your specification against your part's traces in [`traces/corpus/`](traces/corpus/): it should permit every `accept` trace and forbid every `reject` trace.  Where it disagrees with a trace, one of them is wrong, and finding out which is the point.  Eleven criteria are beyond any trace, because they hold for every input, concern memory or the driver, or concern a build; [`03-requirements.md`](icd/03-requirements.md) §"Criteria no single-part trace witnesses" says, for each, why, and how a tool might cover it.
4. If you implement the part, implement its header under the rules of [`07-c-api.md`](icd/07-c-api.md), and it will link with every other group's parts.

## Checking and building

```
make check     # the C API, the trace corpus, the documents, and the rendered ICD
make icd       # render the whole ICD to icd/rendered/, as HTML and PDF
make help      # every target
```

`make check` runs four checks.  `tools/check-c-api.sh` needs a C compiler; it also uses a GCC with `-fdump-ada-spec` and `rustc` when it finds them, and with clang it compiles every header and skeleton source under `-Weverything -Werror` and runs the Clang Static Analyzer over them.  `tools/validate-traces.py` and `tools/check-docs.py` need Python 3.  The fourth confirms that the renderings in `icd/rendered/` were made from the sources as they now are.

After changing the ICD, `make icd` renders it again.  That needs pandoc 3, XeLaTeX, and TeX Live's Libertinus and DejaVu fonts (on Debian and Ubuntu, `texlive-xetex` and `texlive-fonts-extra`).  The rendering fails on any warning, a missing glyph or a link to nowhere included.

`make ci` is the stricter gate a change must pass: a check that cannot run for want of a tool fails instead of being skipped, and the ICD is rendered afresh into `build/` and compared with the committed renderings.  When your pandoc and XeTeX are the pinned ones (`PINNED` in `tools/render/render-icd.py`), the comparison is byte for byte.  When they are not, fonts and layout differ, so it compares their text, through `pdftotext` (poppler): that shows the renderings are current, but not that they hold nothing their text does not show.  `make ci VERIFY=--strict` refuses the text comparison.  The targets follow Sigil Logic's shared build verbs, so `make cv`, `make cd`, `make ai-sync`, and `make metrics` exist too; each says what it does here, or why it has nothing to do.

## License

Copyright (C) 2026 Sigil Logic.

Everything here, the code included, is licensed under the [Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License](LICENSE) (SPDX `CC-BY-NC-SA-4.0`), with one exception: the files in [`standards/rfc/`](standards/rfc/) and [`standards/errata/`](standards/errata/) are the RFC Editor's documents and records, as retrieved, and this license does not cover them.  Every file that can carry a comment carries the notice; the JSON files, and `day-one/prompt.txt`, cannot, and this section is their notice.

## Status

Version 0.1.1 is a first complete draft, under review.  Not yet here: concrete test vectors for the crypto provider (the corpus writes cryptographic values symbolically); the windowed variant of RFC 7440; end-to-end traces of a whole composition; and a driver that runs a trace against a linked part.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
