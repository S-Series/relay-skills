---
name: handoff-compress
description: Shrink a handoff file that has grown too long. Moves old history to an archive file (nothing is deleted) and keeps the live file short and current. Use when the user says compress, condense, shorten or clean up a handoff, or when a handoff file is long and mostly old log entries.
---

# handoff-compress

Handoff files only grow. Every session adds a Done item and a Log line, and after a few weeks the next agent has to read pages of history to find the three things that matter. This skill cuts the live file back to what is true now and moves the rest to an archive, so nothing is lost.

## Rules

- Never delete history. Everything you remove from the live file goes into the archive first.
- Never drop an open item: unchecked next steps, "Needs the user", requests to other agents, known gotchas. Keep them word for word.
- Check before you keep. If a handoff line says "tests failing" or "branch not merged", confirm it against the repo before you carry it over. Drop or fix lines that are no longer true, and say so in the report.
- Keep every commit hash and file path you move, so the archive stays searchable.
- Don't add new facts. This is a cleanup, not a rewrite of what happened.
- Don't change code, and don't commit. Suggest `/relay:commit` when you finish.

## Whose file can you compress

- **Solo:** the topic's handoff file.
- **Multi-agent:** only your own `<agent>.md`. Condense `plan.md` only if you are the lead. If another agent's file is the long one, tell the user and let that agent do it.

## When to compress

Condense when the file passes about 150 lines, or the Log has more than ten entries, or the user asks. If the file is already short, say so and stop.

## Steps

1. Read the live file in full. Check `git status` and `git log --oneline -10` so you know the real state.
2. Split the content into two piles:
   - **Keep live:** goal or role, current state, open next steps, needs the user, requests to other agents, git state, gotchas that still apply, key files.
   - **Archive:** finished Done items, old Log lines, resolved decisions, notes about problems that are fixed.
3. Append the archive pile to `handoff/archive/<topic>.md` (or `handoff/<topic>/archive/<agent>.md` in multi-agent mode). Create the file if it doesn't exist. Put a dated heading above the block, for example `## Archived 2026-12-17 (through d57a206)`. Never overwrite earlier archived blocks.
4. Rewrite the live file:
   - Replace the Done section with two or three lines on what exists now, and the last commit hash.
   - Replace the Log with the last three entries, plus one line: `Older history: handoff/archive/<topic>.md`.
   - Fix any lines you found to be out of date.
5. Report the size before and after, what moved to the archive, and any line you corrected or dropped because it was stale.
6. Suggest `/relay:commit`. The archive and the live file go in the same `docs(handoff)` commit.

## Example

Before (live file, 212 lines): 14 Done items, 19 Log lines, three fixed bugs described in Gotchas.

After (live file, 58 lines):

```markdown
## Done
- Settings screen and endpoint are in and tested. Last commit: 81bab07.
- Earlier work: handoff/archive/settings.md

## Log
- 2026-12-16 ui: wired the form to the endpoint
- 2026-12-17 backend: added validation
- 2026-12-17 ui: fixed the focus bug
- Older history: handoff/archive/settings.md
```
