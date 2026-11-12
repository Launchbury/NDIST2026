---
name: <tool>-<task>
description: Use when <the tasks, file types, and situations this applies to>. Covers <what it does>. Not for <what it does not cover>.
---

# <Tool>: <task>

<One paragraph: what this skill makes the agent able to do, and why doing it
by hand goes wrong.>

## Procedure

1. <Set up: locate the source documents, the specification, and the build.>
2. <Invoke the tool, with the exact command and the flags that matter.>
3. <Read the output, including failures and counterexamples.>
4. <Respond to each kind of failure, naming the legitimate responses.>
5. <Record the result where it survives the session: a file, not the chat.>

## Acceptance

The work is done when:

- [ ] <the tool reports success, stated as a command and its exit condition>
- [ ] <every property traces to a requirement, and every requirement to source text>
- [ ] <the check runs under an explicit time and memory bound>

State these so that the tool decides, not the agent.

## Prohibitions

Never:

- <insert `sorry`, `admit`, or the equivalent escape hatch in your tool>
- <add an axiom or assumption to make a goal discharge>
- <weaken a postcondition, narrow a type, or delete a failing check>
- <report success on the strength of the model's own assessment>

If a goal will not discharge, say so and stop. An honest failure is a result.

## Traceability

Every property names the requirement it captures, and every requirement cites
the source text it came from, so that a reviewer can ask whether the property
says what the source says.

```
<the citation format for this tool, as a comment or attribute>
```

## Examples

<One task that should trigger this skill, and one that should not.>
