---
name: cryptol-protocol-properties
description: Use when specifying a network protocol state machine in Cryptol and proving properties about it, especially when the specification derives from an RFC or other normative document. Covers requirement extraction, property authoring, and bounded proof. Not for implementation work or for Cryptol's bitvector arithmetic in isolation.
---

# Cryptol: protocol properties traced to a normative source

A model of a protocol can be internally consistent and still describe the
wrong protocol.  Properties stated against the model prove only that the
model does what its properties say.  They establish nothing about the
standard unless each property is traced back to the text it came from.
This skill exists to force that trace.

## Procedure

1. Locate the normative documents, including the ones that update the base
   RFC.  For TFTP that means RFC 1350 and RFC 1123 section 4.2.3.1, not RFC
   1350 alone.  Record the document numbers and section numbers.
2. Extract behavioral requirements before writing any Cryptol.  Each gets an
   identifier, a statement, and a quotation of the source text it came from.
3. Model the state machine.  Choose widths from the standard, never for the
   convenience of the solver: a block number is 16 bits because RFC 1350 says
   so.
4. Write one property per requirement.  Each property's comment names the
   requirement identifier.
5. Run `:check` first for cheap refutation, then `:prove` under an explicit
   solver time bound.
6. Record the result in a derivation record under version control, naming the
   Cryptol version, the solver, and the solver version.

## Acceptance

The work is done when:

- [ ] `:prove` reports Q.E.D. for every property, under a stated time bound
- [ ] every property names the requirement it captures
- [ ] every requirement quotes the source text and cites its section
- [ ] every type width cites the field width in the standard
- [ ] the requirement set covers the normative companions, not the base RFC alone

## Prohibitions

Never:

- narrow a type to make a property discharge; narrowing a type silently
  narrows every property quantified over it
- introduce an oracle or an uninterpreted event where the standard specifies
  a predicate over observable state
- state a property against the model where the requirement is about the
  protocol
- run `:prove` without a bound; an unbounded gate can run for hours and
  return no verdict
- report success when `:check` passed but `:prove` did not; say which ran

## Traceability

```cryptol
// SL-REQ-TFTP-004: the receiver of a duplicate ACK MUST NOT resend data.
// RFC 1123 S4.2.3.1: "an implementation MUST NOT resend the current
// DATA packet in response to a duplicate ACK" (Sorcerer's Apprentice).
property no_sorcerers_apprentice st ack = ...
```

A property without this comment is not finished.

## Examples

**Triggers this skill:** "Model the TFTP server state machine in Cryptol and
prove the transfer requirements from the RFC."

**Does not trigger this skill:** "Explain how Cryptol's `take` and `drop`
work on sequences."
