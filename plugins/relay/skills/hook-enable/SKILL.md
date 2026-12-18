---
name: hook-enable
description: Turn the relay hooks on for this repository. While they are on, a session starts with a short digest of who holds which task and files, edits to files another agent holds ask for confirmation first, and your own edits are recorded on your task. Use when the user says enable relay hooks or wants agents to coordinate by themselves.
---

# hook-enable

Turn the relay hooks on for the current repository.

## What the hooks do while on

1. **Session start:** a short digest lists who holds which task and files, new log rows, and whether `handoff/` has grown expensive to read. A new session also gets one line on how to claim and release. Nothing else from `handoff/` is loaded.
2. **Before an edit:** if another agent holds the file, the user is asked to confirm. When nobody is there to confirm, the edit is refused and you should leave that file. If you hold no task yet, you get one short reminder per session. Otherwise nothing is printed.
3. **After an edit:** the file is recorded on your task. Nothing is printed.

There is no hook at session end. A claim stays until you release it, and is shown as stale after 24 hours without edits.

The on/off switch is stored in the repository's git folder (`.git/relay/enabled`), so it is shared by all worktrees and never shows up in `git status`.

## Steps

1. Find the script and enable:

   ```bash
   RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
   bash "$RELAY" enable
   ```
Shell variables may not survive from one command to the next. If `$RELAY` comes up empty, resolve the path once and write it out in full, or use the path the `[relay]` digest printed.


2. If `handoff/` doesn't exist, run `bash "$RELAY" init`, then follow the first-time setup in the `handoff` skill.
3. Print the digest once so the user sees what agents will get: `bash "$RELAY" digest`.
4. Tell the user:
   - The edit hooks work right away. The digest appears from the next session.
   - Other agents (Codex, Gemini) have no hooks. They are protected only if they claim their tasks with the same script.
   - On a small repository with one agent the digest can cost more than it saves. Turn the hooks off there with `/relay:hook-disable`.

Don't edit settings files. Don't commit.
