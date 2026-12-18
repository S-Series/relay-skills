---
name: commit
description: Split your pending changes into separate local commits, mark which agent made each one, and keep the handoff task file and work log in step. Stays out of files other agents hold. Never pushes. Use when the user asks to commit, organize changes, or clean up a dirty working tree.
---

# commit

Turn your working-tree changes into clean, separate **local** commits. Keep the `handoff/` task file and `work-log.md` (see the `handoff` skill) in step with what you committed. When several agents share the folder, commit only your own work.

```bash
RELAY="$(ls -d .agents/skills/handoff/scripts/relay.sh ~/.agents/skills/handoff/scripts/relay.sh 2>/dev/null | head -n1)"
```

Shell variables may not survive from one command to the next. If `$RELAY` comes up empty, resolve the path once and write it out in full.

## Hard rules

- Never push. Never force anything.
- Never delete or merge branches, switch branches, prune worktrees, or reset or discard changes unless the user asked for that exact action.
- Never commit secrets (`.env`, credentials, key files). Warn the user if any are pending.
- Never mix unrelated changes in one commit. Leave them uncommitted and report them.
- Files under `handoff/` never share a commit with code.
- Never commit a file another agent holds.
- Don't mark a task `done`. Only the user's check makes it `done`, and the user says so.

## Know who you are

Use the agent name the user gave you or the `owner` in your task file. You are `codex`. If other agents may be working here and you don't know your name, ask.

## Steps

1. Run `git status --short` and `git diff --stat` (and `git diff` only where you need the detail).
2. **Nothing pending:** report the repo state (branch, ahead/behind, unmerged branches, worktrees) and stop. Don't clean anything up.
3. Run `bash "$RELAY" mine --agent codex`. It sorts the changes for you, and it works before and after `release`:
   - `mine:` it is inside the files or folders you claimed. Commit it.
   - `held-by-other:` another agent holds it. Leave it and name the owner in the report.
   - `unclear:` nobody recorded it (edited by a script, by hand, or by an agent without hooks). If you know you changed it in this session, say so in the plan. Otherwise ask the user before committing it.
   - `handoff:` goes in the handoff commit at the end.
4. Group your files by purpose (feature, fix, refactor, tests, docs, config). One commit, one purpose.
5. Show the plan: files and message for each commit, and the task they belong to. Wait for the user's OK unless they already said to go ahead.
6. Commit by naming the files, so that nothing another agent has staged in the same folder gets swept in:

   ```bash
   git add -- <new files only>
   git commit -m "<message>" -- <file> <file> ...
   ```

   Never use `git add -A`, `git add .` or a bare `git commit`. If git reports `index.lock`, another agent is committing: wait a few seconds and try once more, then stop and report. Match the repo's message style (`git log --oneline -10`); a short imperative subject is the default. End the body with a trailer so the history shows who did what:

   ```
   Agent: <name>
   ```

7. Update the handoff (if `handoff/` exists). Put the commit hashes under Done in the task file and fix Next and Blockers. Then log them. If you still hold the task:

   ```bash
   bash "$RELAY" release --agent codex --status review --note "commits abc1234, def5678; not play-tested"
   ```

   If you already released it: `bash "$RELAY" log --agent codex <slug> --note "commits abc1234, def5678"`. Use `done` only if the user says the work is checked.
8. Commit the handoff files the same way, on their own: `docs(handoff): <slug> after <short hash>`, with the same `Agent:` trailer. Commit only your task file and `work-log.md`, not other agents' task files.
9. Don't push.

If there is no `handoff/` folder, skip steps 7 and 8 and suggest `the `handoff` skill` in the report.

## Report

- Commit hashes and messages: code commits first, then the handoff commit
- The task and status each commit leaves behind
- Files left uncommitted, and why. Name the owner for any file another agent holds.
- Unpushed commits: `git log @{upstream}..HEAD --oneline` (or the last few commits if there is no upstream)
- A reminder that nothing was pushed

To see who did what later: `git log --grep='^Agent: codex' --oneline`.
