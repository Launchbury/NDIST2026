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
them.  Name the tool, the file types, and the tasks.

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
