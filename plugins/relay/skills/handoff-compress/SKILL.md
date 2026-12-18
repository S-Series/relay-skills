---
name: handoff-compress
description: Shrink the handoff folder. Moves finished tasks and their log rows into handoff/archive/, which agents never read, and shortens long task files. Nothing is deleted. Use when the user says compress, condense, shorten or clean up the handoff, or when work-log.md or a task file is long.
---

# handoff-compress

Handoff files only grow. Agents read the digest, the end of the log and the task they work on, so old history costs tokens only if it sits in those files. This skill moves finished work into `handoff/archive/`. Agents are told not to read that folder, so it costs nothing there. Nothing is lost, and git history keeps every version.

```bash
RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
```

## Rules

- Never delete history. What leaves a live file goes into `archive/` first, word for word.
- Never edit a work-log row. Rows are only moved, whole and unchanged, by the script.
- Never drop an open item: unchecked Next steps, Blockers, things marked unverified.
- Check before you keep. If a line says "tests failing" or "branch not merged", confirm it against the repo before carrying it over. Fix or drop lines that are no longer true, and say so in the report.
- Keep every commit hash and file path you move, so the archive stays searchable.
- Don't add new facts. This is cleanup, not a rewrite.
- Don't touch a task another agent holds (`bash "$RELAY" status`). Tell the user instead.
- Don't change code, and don't commit. Suggest `/relay:commit` when you finish.

## Step 1: archive finished tasks (the script does the moving)

1. Preview: `bash "$RELAY" archive --dry-run`. It lists tasks with `status: done` whose last log row is also `done`.
2. Show the user the list and the row count. Moving rows out of `work-log.md` needs their OK.
3. Apply: `bash "$RELAY" archive`. For each task it moves `handoff/<slug>.md` to `handoff/archive/<slug>.md` and its log rows, unchanged and in order, to `handoff/archive/work-log.md`. It leaves one link line at the end of `work-log.md`.
4. Relative links in the moved files keep working because the files stay one folder down.

## Step 2: shorten long task files (you do this, only for open tasks)

Compress a task file past about 150 lines.

1. Read the file and run `git log --oneline -10` for the real state.
2. Keep live: front matter, goal, Next, Blockers, and two or three lines saying what exists now with the last commit hash.
3. Append the finished Done items and resolved notes to `handoff/archive/<slug>.md` under `## Archived YYYY-MM-DD (through <hash>)`. Never overwrite earlier blocks.
4. In the live file, replace them with the short summary and one line: `Earlier history: archive/<slug>.md`.

## Step 3: current-state.md

Drop tasks that are now `done` from any "In review" table. Keep the rules and the verification state, and fix any line that is no longer true.

## Report

- Files and rows moved, and the size of the live files before and after (lines)
- Lines you corrected or dropped because they were out of date
- A reminder that agents don't read `handoff/archive/`
- A suggestion to run `/relay:commit`. Live and archive files go in the same `docs(handoff)` commit.

## Example

A project has 58 files in `handoff/`, 110 log rows, and 7 tasks with `status: done`. After `archive`, those 7 task files and their 7 rows sit in `archive/`; 103 rows and 51 task files stay live. Only `done` tasks move. Tasks left in `review` stay, so mark them `done` once the user has checked them.
