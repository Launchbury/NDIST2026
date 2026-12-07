# Pinned standards

**Status**: Draft for review  
**Version**: 0.1.0  
**Date**: 2026-12-04  
**Project**: NDIST 2026 PQ-TFTP demonstrator  
**License**: Copyright (C) 2026 Sigil Logic.  [CC BY-NC-SA 4.0](../LICENSE)  

---

The standards this ICD cites, as retrieved from the RFC Editor, each with a provenance record giving its source URL, retrieval time, status, and SHA-256.  A requirement that cites "RFC 1350 §6" means section 6 of the file here, not whatever a search engine returns.

| File | Document | Status | Cited for |
|---|---|---|---|
| `rfc/rfc1350.txt` | The TFTP Protocol (Revision 2) | Internet Standard | the base protocol |
| `rfc/rfc1123.txt` | Requirements for Internet Hosts: Application and Support | Internet Standard | §4.2: the duplicate-ACK rule, adaptive timeout, broadcast requests, modes |
| `rfc/rfc2347.txt` | TFTP Option Extension | Draft Standard | OACK, ERROR 8, the 512-octet request ceiling |
| `rfc/rfc2348.txt` | TFTP Blocksize Option | Draft Standard | `blksize` |
| `rfc/rfc2349.txt` | TFTP Timeout Interval and Transfer Size Options | Draft Standard | `timeout`, `tsize` |
| `rfc/rfc7440.txt` | TFTP Windowsize Option | Proposed Standard | `windowsize`, the WindowSize variant only |
| `rfc/rfc2119.txt`, `rfc/rfc8174.txt` | Key words for use in RFCs | Best Current Practice | MUST, SHOULD, MAY |

`errata/` holds the RFC Editor's errata records for the six TFTP documents.  Two verified errata on RFC 1350 §6 disagree with each other about the parenthetical "(i.e., Datagram length < 516)"; PQT-REQ-205 explains which text it follows and why.  `errata/provenance.json` records the retrieval of the whole errata database these records were partitioned from.

To verify a document: `shasum -a 256 rfc/rfc1350.txt` and compare with `sha256` in `rfc/rfc1350.provenance.json`.

The post-quantum primitives (ML-KEM, FIPS 203; SLH-DSA, FIPS 205) are not pinned here, because the ICD treats them as abstract functions with fixed sizes ([`../ASSUMPTIONS.md`](../ASSUMPTIONS.md) A-01).  A participant who implements the crypto provider should work from the FIPS documents themselves.

<!--
Local Variables:
auto-fill-function: nil
End:
-->
