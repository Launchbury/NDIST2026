---
name: cryptol-protocol-properties
description: Cryptol models protocol state machines at bit precision; `:prove` discharges a property over all inputs via SMT, while `:check` only samples. Load when modeling a protocol in a `.cry` file and proving properties traced to an RFC or other normative document. Not for implementation work, for proving an implementation equivalent to a model, or for bitvector arithmetic in isolation.
---

# Cryptol: protocol properties traced to a normative source

Cryptol is a functional language whose types carry sizes, which makes a
specification executable and checkable at the bit widths the standard
actually names.  `:prove` discharges a property over all inputs through an
SMT solver and yields real evidence.  `:check` samples inputs and yields
only the absence of a shallow counterexample.

A model of a protocol can be internally consistent and still describe the
wrong protocol.  Properties stated against the model prove only that the
model does what its properties say.  They establish nothing about the
standard unless each property is traced back to the text it came from.
This skill exists to force that trace.

## Invocation

```bash
cryptol --version                    # record this; it goes in the result
cryptol -b properties.icry           # batch mode, the form to use in a check
timeout 600 cryptol -b properties.icry   # with the bound the acceptance check requires
```

Inside the session or the batch script:

| Command | Does |
|---|---|
| `:load Tftp.cry` | Load the module |
| `:t <expr>` | Show the sized type, which is the first debugging move |
| `:check <property>` | Sample inputs; cheap refutation, never evidence |
| `:prove <property>` | Discharge over all inputs via SMT; this is the evidence |
| `:sat <predicate>` | Find one satisfying assignment, used here for reachability |
| `:set prover=z3` | Fix the solver, so the result names which one answered |

Run the whole property set from a batch script rather than by hand.  A
property proved in a REPL session nobody kept is a property nobody can
re-prove.

## Syntax

```cryptol
module Tftp where

// Widths come from the standard.  RFC 1350 gives the block number 2 octets.
type BlockNo = [16]
type Opcode  = [16]

// A record models a packet; field widths are the wire widths, not round numbers.
type Data = { op : Opcode, block : BlockNo, payload : [512][8] }

// A property is a law over all inputs.  :check samples it, :prove discharges it.
property blockWraps (b : BlockNo) = b + 1 != b
```

The constructs this skill uses: sized sequence types `[n]a`, records for
packet layouts, `property` for a law, and the type variable form
`{n} (fin n) => ...` when a property must hold at every length.

## Procedure

1. Locate the normative documents, including the ones that update the base
   RFC.  For TFTP that means RFC 1350 and RFC 1123 section 4.2.3.1, not RFC
   1350 alone.  Record the document numbers and section numbers.
2. Extract behavioral requirements before writing any Cryptol.  Each gets an
   identifier, a statement, and a quotation of the source text it came from.
3. Model the state machine.  Choose widths from the standard, never for the
   convenience of the solver: a block number is 16 bits because RFC 1350 says
   so.  Confirm each width with `:t` before proving anything over it.
4. Write a reachability property for each behavior under test, and discharge
   it with `:sat`, before writing the property that constrains the behavior.
   A transition no trace can reach makes every property about it vacuous.
5. Write one property per requirement.  Each property's comment names the
   requirement identifier.
6. Run `:check` first for cheap refutation, then `:prove` under an explicit
   solver time bound.
7. Record the result in a derivation record under version control, naming the
   Cryptol version, the solver, and the solver version.

## Acceptance

The work is done when:

- [ ] `:prove` reports Q.E.D. for every property, under a stated time bound
- [ ] every behavior under test has a reachability property discharged by `:sat`
- [ ] every property names the requirement it captures
- [ ] every requirement quotes the source text and cites its section
- [ ] every type width cites the field width in the standard
- [ ] the requirement set covers the normative companions, not the base RFC alone
- [ ] the whole set runs from a batch script, and the script is committed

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
- report a property proved when its precondition is unsatisfiable; an
  unreachable guard discharges anything that follows it

## Traceability

```cryptol
// SL-CRY-P004 satisfies SL-REQ-TFTP-004
// SL-REQ-TFTP-004: the receiver of a duplicate ACK MUST NOT resend data.
// RFC 1123 S4.2.3.1: "an implementation MUST NOT resend the current
// DATA packet in response to a duplicate ACK" (Sorcerer's Apprentice).
property no_sorcerers_apprentice st ack = ...
```

Identifiers are `SL-CRY-PNNN` for a property and `SL-CRY-RNNN` for a
reachability property, allocated in sequence and never reused once retired.
A property without this comment is not finished.

## Failures

Error wording varies between Cryptol versions.  Replace these with the text
your version prints, so the agent can match on it.

| The tool says | It means | Do this |
|---|---|---|
| An unsolved size or type constraint | Two widths that must agree do not | `:t` each subexpression and find which one disagrees with the standard.  Fix the model, not the type. |
| `Counterexample` with an assignment | The property is false of the model | Decide which is wrong before touching either: the property may be stronger than the requirement, the model may be missing a guard the standard states, or the requirement may be wrong.  Record which one you concluded. |
| `:check` passes, `:prove` does not finish | Sampling missed what the solver cannot settle | Do not report the `:check`.  Usually an unconstrained size or a quantifier over an infinite sequence; add `fin` constraints and retry. |
| The solver returns unknown, or the bound expires | No verdict | Report no verdict.  A timeout licenses no claim about the property. |
| `Q.E.D.` on a property you expected to fail | Often a vacuous success | Discharge the precondition with `:sat`.  If no assignment satisfies it, the property is empty. |

## Strategy

- Reachability first.  `:sat` on each guard costs seconds and catches the
  model in which the behavior under test cannot occur.
- Prove the small laws about the packet encoding before the laws about the
  transfer.  A failure in the encoding surfaces as a confusing counterexample
  three properties later.
- When a property will not discharge, split it along the cases of the state
  machine and prove the cases separately.  Keep the ones that discharge;
  they narrow where the problem is.
- Fix the solver and the bound before running the set, so that two runs are
  comparable.  A result whose solver is not named cannot be reproduced.
- Stop on a timeout and say so.  The honest report is that the property is
  undecided at this bound with this solver.

## Additional resources

- `PRELUDE.md` holds the domain knowledge behind this skill: what the TFTP
  state machine looks like, and which of its behaviors are easy to model
  wrongly.
- The language reference is at https://cryptol.net.

## Examples

**Triggers this skill:** "Model the TFTP server state machine in Cryptol and
prove the transfer requirements from the RFC."

**Does not trigger this skill:** "Explain how Cryptol's `take` and `drop`
work on sequences."

Written for NDIST 2026 as a worked example of the template in
`templates/SKILL.md`.  The TFTP requirements it cites are real; the
properties are sketched rather than complete.
