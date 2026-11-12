---
name: cryptol-protocol-properties-prelude
description: Domain knowledge for modeling TFTP and similar lock-step file-transfer protocols in Cryptol. Loaded alongside the cryptol-protocol-properties skill.
---

# Cryptol protocol-modeling prelude

What you would tell a new student on their first day modeling a transfer
protocol in Cryptol.

## Vocabulary

A *property* is a law over all inputs, and it is not a test.  `:check`
samples it and `:prove` discharges it; the two words are used
interchangeably in conversation and must not be in a result.

A *block number* in TFTP is a 16-bit counter that wraps.  Wrapping is part
of the protocol, not an overflow bug, and a model that widens the counter to
avoid the wrap has stopped modeling TFTP.

*Lock-step* means one outstanding data packet at a time.  Every requirement
about retransmission depends on it.

## Conventions

Field widths come from the standard's wire format, and each type alias
carries a comment naming the clause that fixes it.  A width without a
citation is a width someone guessed.

Properties live beside the model in the same module, one per requirement,
named after the behavior rather than the requirement number, so that a
counterexample names something a reader recognizes.

Reachability properties are kept even after they pass.  They are the
regression test for the vacuity failure, and they are cheap.

## Traps

The mistakes in this area that look like success:

- A guard no reachable state satisfies.  Everything after it proves, and
  proves nothing.  This is why reachability comes first.
- A property quantified over a sequence whose length is unconstrained.  The
  solver may settle a case the protocol never produces, or fail to settle
  any.
- Modeling the acknowledgment as a function of the data packet rather than
  of the receiver's state.  The Sorcerer's Apprentice behavior is invisible
  in such a model, because the duplicate acknowledgment cannot be expressed.
- Reading RFC 1350 alone.  The behavior that matters most here is fixed in
  RFC 1123, and a model built from the base RFC is a faithful model of a
  protocol nobody runs.

## Costs

`:t` is instant.  `:sat` on a reachability guard is seconds.  `:check` is
seconds and tells you little.  `:prove` over a full transfer with a 512-byte
payload is where the time goes, and it is sensitive to how the payload is
quantified: a property that ranges over every byte of the payload when it
only needs the header will not finish.

Set a bound before every proving run.  Ten minutes for the whole set is a
reasonable starting point for a model this size; raise it deliberately and
record that you did.

## Judging a result

A result is worth having when the property it names traces to a quoted
requirement, the requirement traces to a cited clause, the precondition has
a witness, the solver and its version are named, and the run is reproducible
from a committed script.

A result is hollow when any of those is missing, and the usual missing one
is the witness.  Ask for it first.
