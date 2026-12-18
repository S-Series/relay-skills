---
name: handoff
description: Take, update and release tasks in handoff/ so several agents can share one repository without scanning it again. One file per task, an append-only work log, and a claim on the files you work on. Use when starting or finishing a task, when the user says handoff, wrap up, hand over, save progress, or when setting up handoff/ for the first time.
---

# handoff

Agents (Claude, Codex, Gemini, others) share one repository. `handoff/` is where they tell each other what is taken, what is done, and what is unverified. A new session reads a short digest and only the files it needs. It does not scan the repository.

All bookkeeping goes through one script, so it costs few tokens:

```bash
RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
bash "$RELAY" help
```

(The `[relay]` digest that hooks inject also prints the script path.)

## Reading rules (these save the tokens)

- Start from the digest or `handoff/current-state.md`. Open only the task file you will work on.
- For the log use `tail -n 8 handoff/work-log.md`. Never read all of it.
- Never read `handoff/archive/`. It holds finished work.
- Don't re-read a task file you just edited. Edit it in place.
- Write short lines. Don't paste diffs or long output into handoff files.

## Layout

```
handoff/
  README.md  _TEMPLATE.md  current-state.md  work-log.md
  <slug>.md          one file per task, lowercase slug like storm-gauge
  archive/           finished tasks and their log rows (not read by agents)
```

Front matter of a task file: `owner`, `status` (`todo`, `in-progress`, `blocked`, `review`, `done`), `branch`, `updated`. Body: Done, Next, Blockers.

## First-time setup (the only full look at the repository)

If `handoff/` is missing, run `bash "$RELAY" init`. Then write `handoff/current-state.md` once:

1. Read `README`, `AGENTS.md` or `CLAUDE.md`, and the top-level folder list (`git ls-files | head -n 200`, or the folder names). Don't read source files.
2. Fill in: what the project is, rules to keep (who commits, who pushes, known failing tests), environment facts, and a short verification state.
3. Keep it under about 40 lines. This is the last time anyone should need to survey the repository.

## Start a task

1. Look at the digest (or `bash "$RELAY" status`). If the task or its files are HELD by another agent, stop and tell the user. Don't take it.
2. Claim it. This creates or updates the task file, sets `status: in-progress`, and adds the log row:

   ```bash
   bash "$RELAY" claim <slug> --agent <your name> --role "<what you do>" --files "src/ui/**,src/api/x.cs" --title "Task title" --note "one-line goal"
   ```

   List folders (`dir/**`) rather than many files. If the script prints HELD, stop.
3. Open the new task file and write the goal in one or two lines.

## While working

At meaningful steps (not every edit) add a short line to Done or Next in your task file. With the hooks on, your edited files are tracked by themselves.

## Finish a task

1. Fill in Done (with commit hashes if you have them), Next, Blockers. Mark what you did not verify.
2. Release it. This sets the status, clears your claim, and adds the log row:

   ```bash
   bash "$RELAY" release --status review --note "what was done; what is unverified"
   ```

   Use `--status blocked` if you are waiting on something, `done` only when the user says the work is checked and committed.
3. Suggest `/relay:commit` so the work and the handoff are committed separately.

## Rules

- `work-log.md` is append-only. Never edit or delete an earlier row. Corrections are new rows (`bash "$RELAY" log <slug> --note "correction: ..."`). If the log and a task file disagree, the task file wins.
- Don't touch the files or branch of a task another agent holds. Ask the user.
- Parallel work uses worktrees. Claims are shared between worktrees, so you see each other's.
- Never record secrets or personal data. Write in the project's working language; keep front-matter keys in English.
- When the log passes about 200 rows or task files get long, suggest `/relay:handoff-compress`.
- The hooks can be turned off (`/relay:hook-disable`). Without them, claim and release by hand when other agents are working.
