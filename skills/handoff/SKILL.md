---
name: handoff
description: Take, update and release tasks in handoff/ so several agents can share one repository without scanning it again. One file per task, an append-only work log, and a claim on the task and files you work on. Use when starting or finishing a task, when the user says handoff, wrap up, hand over, save progress, or when setting up handoff/ for the first time.
---

# handoff

Agents (Claude, Codex, Gemini, others) share one repository. `handoff/` is where they tell each other what is taken, what is done, and what is unverified. All bookkeeping goes through one script, so it costs few tokens:

```bash
RELAY="$(ls -d .agents/skills/handoff/scripts/relay.sh ~/.agents/skills/handoff/scripts/relay.sh 2>/dev/null | head -n1)"
bash "$RELAY" help
```

Shell variables may not survive from one command to the next. If `$RELAY` comes up empty, resolve the path once and write it out in full.

You are identified by your agent name and the folder you work in. You are `codex`: pass `--agent codex` on every command, as shown below. One agent holds one task per folder at a time.

## Reading rules (these save the tokens)

- Start with `bash "$RELAY" digest --agent codex`. It lists who holds what in a few lines. Open only the task file you will work on.
- Read `handoff/current-state.md` only when the task needs background, or when the digest says it changed.
- For the log use `tail -n 8 handoff/work-log.md`. Never read all of it.
- Never read `handoff/archive/`. It holds finished work.
- Don't re-read a task file you just edited.
- Write short lines. Don't paste diffs or long output into handoff files.

## Layout

```
handoff/
  README.md  _TEMPLATE.md  current-state.md  work-log.md
  <slug>.md          one file per task, lowercase slug like storm-gauge
  archive/           finished tasks and their log rows (agents don't read it)
```

Front matter of a task file: `owner`, `status` (`todo`, `in-progress`, `blocked`, `review`, `done`), `branch`, `updated`. Body: Done, Next, Blockers.

## First-time setup (the only full look at the repository)

If `handoff/` is missing, run `bash "$RELAY" init --agent codex`. Then write `handoff/current-state.md` once:

1. Read `README`, `AGENTS.md` or `CLAUDE.md`, and the top-level folder names. Don't read source files.
2. Fill in what the project is, environment facts and a short verification state.
3. Keep it under about 40 lines. Rules that must always hold belong in `AGENTS.md` or `CLAUDE.md`, because agents read `current-state.md` only when they need it.

## Start a task

1. Claim it:

   ```bash
   bash "$RELAY" claim --agent codex <slug> --role "<what you do>" --files "src/ui,src/api/x.cs" --title "Task title" --note "one-line goal"
   ```

   `--files` takes files or folders, separated by commas. A folder covers everything under it. Patterns like `*.cs` are not accepted. Claim the narrowest folders that fit, because other agents are asked before they edit anything inside them.
2. If the script prints `REFUSED`, stop. The task or some of its files are held by another agent, or you already hold a task. Tell the user what it said. Use `--force` only when the user tells you to.
3. Open the task file and write the goal in one or two lines.

## While working

- At meaningful steps (not every edit) add a short line to Done or Next in your task file.
- Nothing records your edits for you. List every file or folder you will touch in `--files` when you claim. To add more later, run `claim` again with the same slug.
- Before you edit a file outside the ones you claimed, run `bash "$RELAY" check --agent codex --file <path>`. If it prints that the file is held, don't edit it. Note it under Blockers.
- Don't switch branches while another agent holds a task in the same folder. It changes their files too. Use a worktree for work that needs its own branch.

## Finish or pause a task

1. Fill in Done (with commit hashes if you have them), Next and Blockers. Mark what you did not verify.
2. Release it. This sets the status, adds the log row and clears your claim:

   ```bash
   bash "$RELAY" release --agent codex --status review --note "what was done; what is unverified"
   ```

   Use `--status blocked` when you are waiting on something. Use `done` only when the user says the work is checked and committed.
3. If the script lists files "not recorded as yours", don't commit them without asking the user.
4. Suggest `the `commit` skill`. It still knows which files you edited after the release.

A claim stays until you release it, across sessions. After 24 hours without edits it is shown as stale, and another agent may take it over only if the user says so.

## Rules

- `work-log.md` is append-only. Never edit or delete an earlier row. Corrections are new rows: `bash "$RELAY" log --agent codex <slug> --note "correction: ..."`. If the log and a task file disagree, the task file wins.
- Don't touch the files or branch of a task another agent holds. Ask the user.
- Two sessions of the same agent in the same folder count as one. To run two at once, give each its own worktree.
- Never record secrets or personal data. Write in the project's working language; keep front-matter keys in English.
- If the digest says `TELL THE USER`, tell them, and suggest `the `handoff-compress` skill`.
