---
name: hook-disable
description: Turn the relay hooks off for this repository. The hooks then do nothing and cost no tokens. Claims and handoff files stay as they are. Use when the user says disable relay hooks, pause coordination, or the hooks are getting in the way.
---

# hook-disable

Turn the relay hooks off for the current repository.

## Steps

1. Find the script and disable:

   ```bash
   RELAY="$(ls -d ~/.claude/plugins/cache/relay/relay/*/scripts/relay.sh | sort -V | tail -n1)"
   bash "$RELAY" disable
   ```

2. Run `bash "$RELAY" status`. If claims are still listed, tell the user which ones. Claims expire by themselves after a few hours without edits. To release one now, run `bash "$RELAY" release <slug> --force --status <todo|review|blocked>` only if the user says so.
3. Tell the user that with the hooks off nothing is injected, nothing is checked, and edits are no longer tracked. The `handoff/` files and skills still work when called by hand. Turn the hooks back on with `/relay:hook-enable`.

Don't delete `handoff/` or any claim files yourself. Don't commit.
