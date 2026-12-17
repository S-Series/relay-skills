---
name: handoff-compress
description: Shrink handoff files that have grown too long. Moves old history to archive files (nothing is deleted) and keeps task files and the work log short and current. Use when the user says compress, condense, shorten or clean up the handoff, or when a task file or work-log.md is long.
---

# handoff-compress

Handoff files only grow. Every session adds Done items and log rows, and after a few weeks the next agent has to read pages of history to find the three things that matter. This skill moves old history out of the way. Nothing is lost.

## Rules

- Never delete history. Whatever leaves a live file goes into an archive file first, word for word.
- Never edit a work-log row. Rows may only be moved, whole and unchanged, and only with the user's OK (see below).
- Never drop an open item: unchecked Next steps, Blockers, things marked unverified. Keep them word for word.
- Check before you keep. If a line says "tests failing" or "branch not merged", confirm it against the repo before carrying it over. Fix or drop lines that are no longer true, and say so in the report.
- Keep every commit hash and file path you move, so the archive stays searchable.
- Don't add new facts. This is cleanup, not a rewrite of what happened.
- Don't compress a task another agent holds as `in-progress`. Tell the user instead.
- Don't change code, and don't commit. Suggest the `commit` skill when you finish.

## When to compress

Compress a task file past about 150 lines, `work-log.md` past about 200 rows, or when the user asks. If everything is short, say so and stop.

## Task files

1. Read the task file and check `git log --oneline -10` for the real state.
2. Keep live: front matter, goal, Next, Blockers, and two or three lines saying what exists now with the last commit hash.
3. Move to `handoff/archive/<slug>.md` the finished Done items and resolved notes. Add them under a heading `## Archived YYYY-MM-DD (through <hash>)`. Never overwrite earlier blocks.
4. In the live file, replace the moved Done items with the short summary and one line: `Earlier history: archive/<slug>.md`.

## work-log.md

The log is append-only, so be careful here. Ask the user before you touch it.

1. Find tasks whose last row is `done` and older than about 30 days.
2. Move all rows of those tasks, whole and unchanged, to `handoff/work-log-archive.md` (same folder, so the task links keep working). Keep the table header there, and keep the rows in their original order.
3. Leave one line under the table in `work-log.md`: `Older rows for finished tasks: work-log-archive.md`.
4. Leave rows of open tasks (`todo`, `in-progress`, `blocked`, `review`) where they are.

## current-state.md

If it lists tasks that are now `done`, drop them from the "In review" table. Keep the rules and the verification state, and fix any line that is no longer true.

## Report

- Size before and after (lines) for each file
- What moved to which archive file
- Lines you corrected or dropped because they were out of date
- A suggestion to run the `commit` skill. Archive files and live files go in the same `docs(handoff)` commit.

## Example

Before: `clear-lamp.md` has 212 lines: 14 Done items, three resolved gotchas.

After (58 lines):

```markdown
## Done

- Lamp storage and result screen are in and tested. Last commit: 81bab07.
- Earlier history: archive/clear-lamp.md
```
