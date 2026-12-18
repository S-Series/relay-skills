---
name: commit
description: Split your pending changes into separate local commits, mark which agent made each one, and keep the handoff task file and work log in step. Stays out of files other agents hold. Never pushes. Use when the user asks to commit, organize changes, or clean up a dirty working tree.
---

# commit

Turn your working-tree changes into clean, separate **local** commits. Keep the `handoff/` task file and `work-log.md` (see the `handoff` skill) in step with what you committed. When several agents share the repo, commit only your own work.

```bash
RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
```

## Hard rules

- Never push. Never force anything.
- Never delete or merge branches, prune worktrees, or reset or discard changes unless the user asked for that exact action.
- Never commit secrets (`.env`, credentials, key files). Warn the user if any are pending.
- Never mix unrelated changes in one commit. Leave them uncommitted and report them.
- Files under `handoff/` never share a commit with code.
- Never stage files that another agent holds (`bash "$RELAY" status` lists the claims).
- Don't mark a task `done`. Only the user's check and commit makes it `done`, and the user says so.

## Know who you are

Use the agent name the user gave you or the `owner` in your task file. If nobody gave you one and other agents may be working here, ask. Use `solo` only when you are the only agent.

## Steps

1. Run `git status --short` and `git diff --stat` (and `git diff` only where you need the detail).
2. **Nothing pending:** report the repo state (branch, ahead/behind, unmerged branches, worktrees) and stop. Don't clean anything up.
3. Find out which files are yours. With the relay hooks on, `bash "$RELAY" mine` lists the files this session edited and the task it holds. Without hooks, use the task file and your memory of this session. Don't read all of `work-log.md`; `tail -n 8` is enough.
4. Sort the changed files into three piles:
   - **Mine:** edited in this session, or listed in a task you hold.
   - **Someone else's:** inside the files of a claim another agent holds. Leave them alone and name the owner in the report.
   - **Unclear:** nobody claims them and you didn't touch them. Ask the user before staging.
5. Group *my* files by purpose (feature, fix, refactor, tests, docs, config). One commit, one purpose. Changes under `handoff/` go in their own last commit.
6. Show the plan: files and message for each commit, and which task each belongs to. Wait for the user's OK unless they already said to go ahead.
7. Make the code commits with `git add <specific files>` (never `git add -A` or `git add .`). Match the repo's message style (`git log --oneline -10`); a short imperative subject is the default. End the body with a trailer so the history shows who did what:

   ```
   Agent: <name>
   ```

8. Update the handoff (if `handoff/` exists). Put the commit hashes under Done in the task file and fix Next and Blockers. Then log them. If you still hold the task:

   ```bash
   bash "$RELAY" release --status review --note "commits abc1234, def5678; not play-tested"
   ```

   If you already released it, add a row instead: `bash "$RELAY" log <slug> --note "commits abc1234, def5678"`. Keep the status as it is (usually `review`). Use `done` only if the user says the work is checked.
9. Commit the handoff changes on their own: `docs(handoff): <slug> after <short hash>`, with the same `Agent:` trailer.
10. Don't push.

If there is no `handoff/` folder, skip steps 8 and 9 and suggest `/relay:handoff` in the report.

## Report

- Commit hashes and messages: code commits first, then the handoff commit
- The task and status each commit leaves behind
- Files left uncommitted, and why. Name the owner for any file another agent holds.
- Unpushed commits: `git log @{upstream}..HEAD --oneline` (or the last few commits if there is no upstream)
- A reminder that nothing was pushed

To see who did what later: `git log --grep='^Agent: claude' --oneline`.
