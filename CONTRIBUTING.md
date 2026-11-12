# Contributing a skill

## Layout

One directory per tool, under `skills/`:

```
skills/<your-tool>/
  SKILL.md      the skill itself
  PRELUDE.md    the domain knowledge behind it
  examples/     optional: a small specification the skill was tested on
```

If two people bring the same tool for different tasks, use
`skills/<tool>-<task>/` and say so in the description.

## Write it

Start from `templates/SKILL.md` and `templates/PRELUDE.md`.  Both are
Markdown with YAML front matter.  The front matter needs a `name` and a
`description`; everything else is the body.

The `description` is the only part of your skill that is always in the
agent's context, and it is what decides whether the body ever loads.  Write
it for a reader deciding whether this skill applies to the task in front of
them.  Name the tool, the file types, and the tasks.  Say what kind of
result the tool gives, too: proving over all inputs, sampling, searching
within a bound, and sound-but-incomplete analysis are different claims, and
an agent that does not know which one it has will overstate it.

The template carries comments explaining each section and why it is there.
Delete them as you fill the section in.  They are guidance for you, and
anything left in the file is loaded into the agent's context when the skill
fires.

Five parts are required: the `description`, which is the trigger, and then
Procedure, Acceptance, Prohibitions, and Traceability.  The template offers
several more, each drawn from skills we run in production:

| Section | Add it when |
|---|---|
| Invocation | the tool needs more than one command to start, or has an MCP server |
| Syntax | an agent unfamiliar with the tool would invent syntax |
| Failures | the tool's errors are worth a catalog, which is usually |
| Strategy | there is an order of effort that an expert knows and a manual page does not |
| Additional resources | anything bulky belongs beside `SKILL.md` rather than in it |

The Failures section earns its place more often than people expect.  Quote
the tool's error text as the tool prints it, give the cause, and give the
legitimate responses in the order to try them.  Say which failures are not
the agent's to fix: a counterexample can mean the property is too strong,
the model too weak, or the claim false, and an agent told only to make the
error go away will always choose the first.

Keep the finished `SKILL.md` under 500 lines, which is the documented limit.
A reference file beside it is loaded only when the skill says it is needed.

`skills/example-cryptol/` is a worked example of all of this.

## Test it

Before opening a pull request:

1. Start a fresh session (`/clear`).
2. Give a task that should trigger the skill.  Confirm it loads, with
   `/skills`.
3. Give a task that should not trigger it.  Confirm it does not.
4. Run the skill's own acceptance check and confirm the tool reports success.

Step 2 is the one people skip.  A skill whose description never matches a
task is never loaded, and it will look like it works because nothing
contradicts it.

## Open a pull request

One tool per pull request.  In the description, say:

- which tool, and which version you tested against;
- what task you gave it in step 2 above;
- what the acceptance check was, and that it passed.

Review is by another participant where possible, on the principle that the
author of a thing is the wrong person to referee it.

## What makes a good contribution

The skills worth having encode judgment that currently lives only with tool
authors and their students: how to state a lemma that is not vacuous, how to
read a particular failure and which responses to it are illegitimate, which
bound to set before the solver runs.

A skill that only restates the tool's manual page is not worth loading.  A
skill that encodes what you know and the manual does not is the whole point.

The two sections where that knowledge actually lands are Prohibitions and
Failures.  Every tool has shortcuts that make it report success without
establishing anything, they differ between tools, and they are invisible in
the output: an admitted goal and a proved one look alike in a summary line.
Name yours.  The one worth naming most is the vacuous success, where the
property holds because nothing can satisfy its precondition, and the skill
should say how to detect it in your tool and require the check.

If you adapted the skill from documentation of your own, say so at the end:
where it came from, and what you removed or generalized on the way.  A later
reader needs to know which parts are your judgment and which were true only
of your repository.
