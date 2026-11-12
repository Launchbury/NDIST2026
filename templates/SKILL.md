---
name: <tool>-<task>
description: <Tool> <one clause on what it is and what kind of result it gives>. Load when <the tasks, file types, and situations this applies to>. Not for <what it does not cover>.
---

<!--
HOW TO USE THIS TEMPLATE

Copy it to skills/<your-tool>/SKILL.md and replace every angle-bracketed
placeholder.  Delete the comments as you go; they are guidance for you, not
instructions for the agent, and everything left in the file is loaded into
the agent's context when the skill fires.

The five parts named in the pre-meeting talk are Procedure, Acceptance,
Prohibitions, Traceability, and the trigger, which is the `description` in
the front matter above.  Those five are the whole requirement.  Everything
below them is optional, and each optional section is here because skills we
run in production earned it.  Add the ones your tool needs and delete the
rest.  Keep the finished file under 500 lines, which is the documented
limit; anything longer belongs in a reference file beside it.
-->

<!--
FRONT MATTER

`name` is the command name and should match the directory.  Lower case,
hyphens, no spaces.

`description` is the trigger, and it is the only part of the skill that is
always resident.  Everything else loads only when the description matches.
A description that is vague about when to load produces a skill that either
never fires or fires on everything.  Three things earn their space in it:

  1. the tool's name, its file extensions, and the tasks it covers;
  2. what kind of result the tool gives, because that governs how far the
     agent may trust it.  "Proves for all inputs", "samples", "searches
     within a bound", and "sound but incomplete" are different claims, and
     an agent that does not know which one it has will overstate the result;
  3. what the skill does not cover, which keeps it from firing on a
     neighboring task it would handle badly.

Write it for a reader deciding whether this skill applies to the task in
front of them.
-->

# <Tool>: <task>

<!--
Open with what the tool is, what class of evidence it produces, and its
honest limit, in a few sentences.  State the limit here rather than burying
it: an agent that does not know a result is bounded will report it as a
proof.  Then say what doing this by hand gets wrong, which is the reason
the skill exists.

If the skill depends on another skill in this repository, name it in
backticks rather than restating it.
-->

<One paragraph: what this skill makes the agent able to do, what kind of
result the tool returns, where that result stops being evidence, and why
doing this by hand goes wrong.>

## Invocation

<!--
OPTIONAL, AND THE FIRST ONE TO ADD.

An agent that has to guess how to start the tool will guess, and a wrong
invocation reads like a tool failure.  Give the version check first, so a
version mismatch surfaces as a version mismatch.

If your tool has an MCP server, say so and prefer it: a structured result
beats scraping a REPL transcript, and `/mcp` confirms the server is live.
Give the command line as the fallback, because it is what participants will
actually have in December.  A table of command to effect is easier for both
a model and a person to scan than a paragraph.
-->

```bash
<tool> --version          # confirm which version is answering
<the two or three commands that do the work>
```

| Command | Does |
|---|---|
| `<command>` | <effect> |

## Syntax

<!--
OPTIONAL.

A short, commented, correct fragment stops the agent inventing syntax, which
is the most common way a session with an unfamiliar prover goes wrong.  Keep
it to the constructs this skill's procedure actually uses.

If your tool's syntax is large or easy to get subtly wrong, a trimmed
grammar earns its place too.  A page of EBNF covering the core constructs is
worth more than several pages of prose.  Put the full grammar in a reference
file beside this one and link it.
-->

```<language>
<a short fragment, commented, exercising the constructs the procedure uses>
```

## Procedure

<!--
REQUIRED.

Numbered steps, in the order an expert does them, including the exact
command and the flags that matter.  Two steps people leave out: locating
the normative sources before writing anything, and recording the result
somewhere that survives the session.
-->

1. <Set up: locate the source documents, the specification, and the build.>
2. <Invoke the tool, with the exact command and the flags that matter.>
3. <Read the output, including failures and counterexamples.>
4. <Respond to each kind of failure, naming the legitimate responses.>
5. <Record the result where it survives the session: a file, not the chat.>

## Acceptance

<!--
REQUIRED.

Acceptance is what the tool reports, never what the agent concludes.  Write
each criterion so that a command decides it.  "The proof is correct" is not
a criterion.  "`<command>` exits zero and reports no unproved goals, under a
stated time bound" is.

Name the bound.  An unbounded check can run for hours and return no verdict,
and an agent waiting on it will fill the silence with an assessment of its
own.
-->

The work is done when:

- [ ] <the tool reports success, stated as a command and its exit condition>
- [ ] <every property traces to a requirement, and every requirement to source text>
- [ ] <the check runs under an explicit time and memory bound>

State these so that the tool decides, not the agent.

## Prohibitions

<!--
REQUIRED, AND THE PART ONLY YOU CAN WRITE.

List the shortcuts that make your tool report success without establishing
anything.  Every tool has them, they differ between tools, and they are
invisible in the output: an admitted goal and a proved one look alike in a
summary line.

The four families worth covering, in whatever form your tool takes them:

  - the escape hatch that discharges a goal without proving it;
  - the added axiom or assumption that makes a goal go away;
  - the weakened property, narrowed type, or deleted check that makes a
    failure disappear rather than explaining it;
  - the vacuous success: a property quantified over an empty domain, a
    hypothesis that is already contradictory, a model in which the behavior
    under test cannot occur.

The last family is the one that catches people.  Say how to detect it in
your tool, and require the check.
-->

Never:

- <insert `sorry`, `admit`, or the equivalent escape hatch in your tool>
- <add an axiom or assumption to make a goal discharge>
- <weaken a postcondition, narrow a type, or delete a failing check>
- <treat a bounded or sampled result as a proof, or report one as the other>
- <report success on the strength of the model's own assessment>

If a goal will not discharge, say so and stop. An honest failure is a result.

## Traceability

<!--
REQUIRED.

Every property names the requirement it captures, and every requirement
cites the source text it came from, so that a reviewer can ask whether the
property says what the source says.  This is the requirement participants
are most tempted to skip, and it is the one that decides whether a reviewer
can tell a faithful model from a plausible one.

Give the citation format as a comment or attribute in your tool's own
syntax, and fix an identifier scheme before anyone writes the second
property.  A scheme of the shape SL-<TOOL>-<KIND>NNN, allocated in sequence
and never reused once retired, is enough.  Annotate as you author; a
traceability pass done at the end is a pass that invents citations.
-->

```
<the citation format for this tool, as a comment or attribute>
```

## Failures

<!--
OPTIONAL, AND THE HIGHEST-VALUE SECTION AFTER THE PROHIBITIONS.

A catalog of what the tool's failures mean.  Quote the error text as the
tool prints it, so the agent can match on it, then give the cause and the
legitimate responses in the order to try them.

Be explicit about the failures that are not the agent's fault to fix.  A
counterexample can mean the property is too strong, or the model too weak,
or that the claim is false and has to change.  An agent told only to make
the error go away will choose the first of those every time.
-->

| The tool says | It means | Do this |
|---|---|---|
| `<verbatim error text>` | <cause> | <the legitimate responses, in order> |

## Strategy

<!--
OPTIONAL.

How to spend effort, which is what separates a skill from a manual page.

  - What to check first.  A sanity check that the behavior under test can
    occur at all costs little and catches the vacuous model, which proves
    everything and is worth nothing.
  - How to decompose a goal the tool will not take whole, and which
    intermediate results are worth keeping once proved.
  - Which knobs to reach for, in order, when the tool stalls.
  - When to stop.  Say what a timeout licenses the agent to claim, which is
    nothing.
-->

<Ordered guidance: the sanity check first, then decomposition, then the
knobs, then the stopping rule.>

## Additional resources

<!--
OPTIONAL.

Anything bulky goes in its own file beside SKILL.md and is loaded only when
needed: the full grammar, a worked example, a script the agent runs rather
than reads.  Say what each file holds and when to open it, or it will not be
opened.
-->

- <file.md> holds <what>, and is worth loading when <when>.
- `PRELUDE.md` holds the domain knowledge behind this skill.

## Examples

<!--
REQUIRED IN PRACTICE, BECAUSE IT IS HOW YOU TEST THE TRIGGER.

One task that should load the skill and one that should not.  Use them as
the two prompts in the test described in CONTRIBUTING.md.  The negative
example is the one people omit, and it is the one that catches a description
written so broadly that the skill fires on everything.
-->

**Triggers this skill:** <a task that should load it>

**Does not trigger this skill:** <a neighboring task that should not>

<!--
PROVENANCE

If you adapted this skill from internal documentation, say so in a closing
line: where it came from, and what you removed or generalized on the way.
A later reader needs to know which parts are your judgment and which were
true only of your repository.
-->
