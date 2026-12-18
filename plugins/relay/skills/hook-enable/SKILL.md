---
name: hook-enable
description: Turn the relay hooks on for this repository. While they are on, agents see a short handoff digest at session start, get asked before editing files another agent holds, and have their edits tracked. Use when the user says enable relay hooks or wants agents to coordinate automatically.
---

# hook-enable

Turn the relay hooks on for the current repository.

## What the hooks do while on

1. **Session start:** a short digest (a few hundred characters) lists the tasks that are held or in progress, who holds them, and the last few new log rows. Nothing else from `handoff/` is loaded.
2. **Before an edit:** if another agent holds the file, the user is asked to confirm. If you hold no task yet, you get one short reminder per session. Otherwise the hook prints nothing.
3. **After an edit:** the file is added to your task's list of touched files. No output.
4. **Session end:** your claim is released. If you edited files and logged nothing, one automatic row is added to `work-log.md`.

The on/off switch is stored in the repository's git folder (`.git/relay/enabled`), so it is shared by all worktrees and never shows up in `git status`.

## Steps

1. Find the script and enable:

   ```bash
   RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
   bash "$RELAY" enable
   ```

   If `${CLAUDE_PLUGIN_ROOT}` is available, `bash "${CLAUDE_PLUGIN_ROOT}/scripts/relay.sh" enable` does the same.
2. If `handoff/` doesn't exist, run `bash "$RELAY" init` to create the folder from templates. Then follow the `handoff` skill's first-time setup to write `current-state.md`.
3. Print the digest once so the user sees what agents will get: `bash "$RELAY" digest`.
4. Tell the user: the edit hooks work right away; the session-start digest appears from the next session. To turn off, run `/relay:hook-disable`.

Don't edit settings files. Don't commit.
