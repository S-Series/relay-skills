---
name: hook-disable
description: Turn the relay hooks off for this repository. The hooks then do nothing and add nothing to the conversation. Claims and handoff files stay as they are. Use when the user says disable relay hooks, pause coordination, or the hooks are getting in the way.
---

# hook-disable

Turn the relay hooks off for the current repository.

## Steps

1. Find the script and disable:

   ```bash
   RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
   bash "$RELAY" disable
   ```
Shell variables may not survive from one command to the next. If `$RELAY` comes up empty, resolve the path once and write it out in full, or use the path the `[relay]` digest printed.


2. Run `bash "$RELAY" status`. If claims are still listed, tell the user which ones. With the hooks off nobody is warned about them. To release one, its owner runs `bash "$RELAY" release`. Release another agent's claim with `--force` only if the user says so.
3. Tell the user what changes: no digest at session start, no check before edits, and edits are no longer recorded. The `handoff/` files and the skills still work. While the hooks are off, `claim` adds a "Started" row to `work-log.md` so other agents can still see who is working. Turn the hooks back on with `/relay:hook-enable`.

Don't delete `handoff/` or any claim files yourself. Don't commit.
