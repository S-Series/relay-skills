---
name: commit
description: Split your pending changes into separate local commits, record which agent made each one, and keep handoff files up to date in their own commit. Stays inside the agent's path boundaries. Never pushes. Use when the user asks to commit, organize changes, or clean up a dirty working tree.
---

# commit

Turn your working-tree changes into clean, separate **local** commits. Keep the `handoff/` files (see the `handoff` skill) in step with what you committed. When several agents share the repo, commit only your own work.

## Hard rules

- Never push. Never force anything.
- Never delete or merge branches, prune worktrees, or reset or discard changes unless the user asked for that exact action.
- Never commit secrets (`.env`, credentials, key files). Warn the user if any are pending.
- Never mix unrelated changes in one commit. Leave them uncommitted and report them.
- Handoff files never share a commit with code.
- Never stage a file another agent owns, even if it is modified and sitting in the working tree.

## Know who you are

Use the agent name from the user or from `handoff/<topic>/plan.md`. If nobody gave you one and other agents may be working here, ask. Use `solo` when you are the only agent.

## Steps

1. Run `git status` and `git diff --stat` (and `git diff` where you need the detail).
2. **Nothing pending:** report the repo state (branch, ahead/behind, unmerged branches, worktrees) and stop. Don't clean anything up.
3. If `handoff/<topic>/plan.md` exists, read your row: the paths you own and the paths that are off limits. Without a plan, treat every changed file as yours, but still skip any file you didn't touch in this session and tell the user.
4. Sort the changed files into three piles:
   - **Mine**: inside the paths I own.
   - **Someone else's**: inside another agent's paths, or off limits. Leave these alone and list them in the report.
   - **Unclear**: owned by nobody. Ask the lead or the user before staging.
5. If `handoff/` exists, read your handoff file. Note the "Next steps" and "Needs the user" items.
6. Group *my* files by purpose (feature, fix, refactor, tests, docs, config). One commit, one purpose. Your handoff file changes go in their own last commit.
7. Show the plan: files and message for each commit. Mark which commits finish a handoff step, and flag changes that match no step. Wait for the user's OK unless they already said to go ahead.
8. Make the code commits with `git add <specific files>` (never `git add -A` or `git add .`). Match the repo's message style (`git log --oneline -10`); a short imperative subject is the default. End the body with this trailer so the history shows who did what:

   ```
   Agent: <name>
   ```

9. Update your handoff file (if `handoff/` exists): check off finished steps, put the new hashes under Done and Git state, and add a Log line. Touch only your own file.
10. Commit that update on its own: `docs(handoff): <topic> state after <short hash>`, with the same `Agent:` trailer.
11. Don't push.

If there is no `handoff/` folder, skip steps 5, 9 and 10, and suggest `/relay:handoff` in the report.

## Report

- Commit hashes and messages: code commits first, then the handoff commit
- Handoff steps checked off, and steps still open
- Files left uncommitted, and why. Name the owner for any file that belongs to another agent.
- Unpushed commits: `git log @{upstream}..HEAD --oneline` (or the last few commits if there is no upstream)
- A reminder that nothing was pushed

To see who did what later: `git log --format='%h %s%n%b' | grep -E '^[0-9a-f]{7,} |^Agent:'`, or `git log --grep='^Agent: ui'` for a single agent.
