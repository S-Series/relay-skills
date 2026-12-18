---
name: handoff-compress
description: Shrink the handoff folder. Moves finished tasks and their log rows into handoff/archive/, which agents never read, clears out tasks that have sat in review, and shortens long files. Nothing is deleted. Use when the user says compress, condense, shorten or clean up the handoff, or when the digest says handoff/ is getting expensive.
---

# handoff-compress

Handoff files only grow. Agents read the digest, the end of the log and the task they work on, so old history costs tokens only while it sits in those files. This skill moves finished work into `handoff/archive/`. Agents don't read that folder. Nothing is lost, and git keeps every version.

```bash
RELAY="$(ls -d .agents/skills/handoff/scripts/relay.sh ~/.agents/skills/handoff/scripts/relay.sh 2>/dev/null | head -n1)"
```

Shell variables may not survive from one command to the next. If `$RELAY` comes up empty, resolve the path once and write it out in full.

## Rules

- Never delete history. What leaves a live file goes into `archive/` first, word for word.
- Never edit a work-log row. Rows are only moved, whole and unchanged, by the script.
- Never drop an open item: unchecked Next steps, Blockers, things marked unverified.
- Never mark a task `done` on your own. Only the user decides that.
- Check before you keep. If a line says "tests failing" or "branch not merged", confirm it against the repo before carrying it over. Fix or drop lines that are no longer true, and say so in the report.
- Keep every commit hash and file path you move, so the archive stays searchable.
- Don't touch a task another agent holds (`bash "$RELAY" status --agent codex`). The script skips those.
- Don't change code, and don't commit. Suggest `the `commit` skill` when you finish.

## Step 1: clear out old review tasks (the user decides)

Only `done` tasks can be archived, so tasks left in `review` pile up.

1. List them: `bash "$RELAY" review-old --agent codex --days 30`.
2. Show the user the list and ask which ones they have checked. One answer for the whole list is fine.
3. Mark only the ones they name: `bash "$RELAY" done --agent codex <slug> <slug> ...`. This adds a `done` row for each.

## Step 2: archive finished tasks (the script does the moving)

1. Preview: `bash "$RELAY" archive --agent codex --dry-run`. It lists tasks with `status: done` whose last log row is `done` and that nobody holds.
2. Show the user the list and the row count. Moving rows out of `work-log.md` needs their OK.
3. Apply: `bash "$RELAY" archive --agent codex`. For each task it moves `handoff/<slug>.md` to `handoff/archive/<slug>.md` and its log rows, unchanged and in order, to `handoff/archive/work-log.md`. It rewrites links in the live files so they point into `archive/`, and links in the moved files so they point back out.

## Step 3: shorten long task files (you do this, only for open tasks)

Compress a task file past about 150 lines.

1. Read the file and run `git log --oneline -10` for the real state.
2. Keep live: front matter, goal, Next, Blockers, and two or three lines saying what exists now with the last commit hash.
3. Append the finished Done items and resolved notes to `handoff/archive/<slug>.md` under `## Archived YYYY-MM-DD (through <hash>)`. Never overwrite earlier blocks.
4. In the live file, replace them with the short summary and one line: `Earlier history: archive/<slug>.md`.

## Step 4: current-state.md

Aim for about 40 lines.

1. Drop tasks that are now `done` from any task table.
2. Move sections that are history (old decisions, resolved problems) to `handoff/archive/current-state-history.md`, word for word, under `## Archived YYYY-MM-DD`.
3. If a rule there must always hold, tell the user it belongs in `AGENTS.md` or `CLAUDE.md`. Don't move it yourself.
4. Fix any line that is no longer true.

## Report

- Files and rows moved, and the size of the live files before and after (`bash "$RELAY" status --agent codex` prints characters and rows)
- Tasks the user marked `done`
- Lines you corrected or dropped because they were out of date
- A suggestion to run `the `commit` skill`. Live and archive files go in the same `docs(handoff)` commit.

## Example

A project has 58 files in `handoff/`, 110 log rows, and 7 tasks with `status: done`. After `archive`, those 7 task files and their 7 rows sit in `archive/`; 103 rows and 51 task files stay live. The 46 tasks in `review` stay until the user says which ones are checked.
