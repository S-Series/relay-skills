---
name: handoff
description: Hand work over between sessions and agents using one file per task plus an append-only work log in handoff/. Use when the user says handoff, wrap up, hand over, save progress, start a task, or switch owner or status. Sets up the handoff/ folder if it doesn't exist.
---

# handoff

Several agents (Claude, Codex, Gemini, or whatever the team uses) and the user share one repository. The `handoff/` folder is where they pass work to each other. Every task gets its own file, and one shared log records who did what.

The record is written for the next reader, who has not seen this session. They should be able to continue from these files alone.

## Layout

```
handoff/
  README.md        how to use this folder (short)
  _TEMPLATE.md     copy this for a new task
  current-state.md summary a new session reads first
  work-log.md      append-only table of who did what
  <slug>.md        one file per task
```

If `handoff/` is missing or incomplete, create the missing files from the templates at the end of this skill. Never overwrite a file that exists.

## Rules

1. **One task, one file:** `handoff/<slug>.md`. The slug is lowercase English with hyphens (`storm-gauge.md`). No dates in file names; the date lives in the front matter and the log. Continuing a task means editing its file, not creating a new one.
2. **Front matter:** `owner`, `status`, `branch`, `updated`. The owner is the agent's name (`claude`, `codex`, `gemini`, `human`, or any other name the team uses).
3. **Status flow:** `todo -> in-progress -> review -> done`, with `blocked` reachable from `in-progress` and back. Write `done` only after the user has checked and committed the work.
4. **Starting, or changing owner or status:** update the task file, then append one row to the end of `work-log.md`.
5. **The log is append-only.** Never edit or delete an earlier row. If a row is wrong, append a correction row. When the log and a task file disagree, the task file wins.
6. **Don't touch another agent's task.** If a task is `in-progress` under someone else, leave its files and branch alone and ask the user.
7. **Parallel work** happens in separate worktrees. Each worktree appends only its own rows, and a merge keeps both sides' rows.
8. **When you stop** (end of session, blocked, ready for review), fill in Done, Next and Blockers. Mark anything you didn't verify as unverified. The next reader must not have to guess.
9. **Reading:** a new session reads `handoff/` first (`current-state.md`, the end of `work-log.md`, then the task file it will work on). Don't scan the rest of the repository. Open the code and docs you need when you need them.
10. **Never record secrets or personal data.**
11. Write in the project's working language. Keep the front-matter keys in English.

## Log row

One row per start or change. Write it so the row alone tells a reader what changed.

```md
| YYYY-MM-DD | owner · role | [task name](slug.md) | status | what was done, what is unverified |
```

The role after the dot tells apart two conversations of the same agent, for example `codex · game systems` and `codex · image generation`.

## Steps

1. Read `handoff/` as in rule 9. Check `git status` and the current branch so what you write matches the repo.
2. **New task:** copy `_TEMPLATE.md` to `<slug>.md`, fill in the front matter and goal, set `status: in-progress`, then append a log row.
3. **Existing task:** open its file. Update the front matter (`owner`, `status`, `updated`), add to Done, Next and Blockers, then append a log row if the owner or status changed or you are starting work.
4. Refresh `current-state.md` only if something it says is no longer true (verification state, rules to keep, what is in review).
5. Tell the user which files you changed and summarize in three lines.
6. Don't commit. Suggest the `commit` skill. If `work-log.md` is getting long or a task file has grown past about 150 lines, suggest the `handoff-compress` skill.

## Templates

### handoff/_TEMPLATE.md

```markdown
---
owner: claude        # claude | codex | gemini | human | other agent name
status: todo         # todo | in-progress | blocked | review | done
branch: main         # work branch or worktree branch
updated: YYYY-MM-DD
---

# Task title

One or two lines on the goal.

## Done

- 

## Next

- 

## Blockers

- None
```

### handoff/work-log.md

```markdown
# Work log

Who took which task and how far it got, oldest first. The last row for a task is its latest state. Open the task link for the owner, branch, verification and what remains.

- Only `done` means the user checked and committed the work. `review` means the owner has finished and is waiting for review.
- Rows are never edited or deleted. Corrections are new rows.

| Date | Owner | Task | Status | Result or what to check next |
| --- | --- | --- | --- | --- |
```

### handoff/current-state.md

```markdown
---
owner: human
status: todo
branch: main
updated: YYYY-MM-DD
---

# Current state (YYYY-MM-DD)

The summary a new agent reads first. Progress and history are in [work-log.md](work-log.md).

## Rules to keep

- Who commits and pushes, and what agents may do.
- Known failing tests that are expected.
- Environment facts (tool paths, versions, what can only run on the user's machine).

## In review

| Task | What it is | Record |
| --- | --- | --- |

## Verification state

- What was run and what passed. What has not been run.
```

### handoff/README.md

```markdown
# handoff/

Agents and the user pass work to each other here.

1. One task, one file: `handoff/<slug>.md`. Copy `_TEMPLATE.md` to start.
2. When you take a task, set `owner` to your name, `status` to `in-progress`, and update `updated`.
3. When you stop, fill in Done, Next and Blockers. Mark what you didn't verify.
4. When a task starts or its owner or status changes, append one row to `work-log.md`. Never edit earlier rows.
5. Don't touch the files or branch of a task another agent holds as `in-progress`.
6. A new session reads this folder first and does not scan the rest of the repository.

Status flow: `todo -> in-progress -> review -> done`; `blocked` from and back to `in-progress`. `done` only after the user has checked and committed.
```
