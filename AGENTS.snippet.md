## Handoff

Several agents work in this repository. Work is recorded in `handoff/`. The `handoff`, `commit` and `handoff-compress` skills (from relay) do the bookkeeping through one script, `relay.sh`, which ships inside the `handoff` skill. This section is the short version for the agent's always-on instructions.

- Don't scan the repository to find out what is going on. Run `relay.sh digest --agent <your name>`: it lists who holds which task and files in a few lines. Then open only the task file you will work on. Don't read all of `handoff/work-log.md`, and never read `handoff/archive/`.
- One task, one file: `handoff/<slug>.md`. Front matter: `owner`, `status`, `branch`, `updated`. Status flow: `todo -> in-progress -> review -> done`; `blocked` from and back to `in-progress`. Write `done` only after the user has checked and committed the work.
- Before real work, claim the task and the files or folders you will touch: `relay.sh claim <slug> --agent <your name> --role "..." --files a,b`. If it prints `REFUSED`, stop and tell the user. One agent holds one task per folder at a time.
- Don't edit files another agent holds. Before you edit a file outside your claim, run `relay.sh check --agent <your name> --file <path>`.
- Don't switch branches while another agent holds a task in the same folder. Use a worktree for work that needs its own branch.
- When you stop, fill in Done / Next / Blockers in the task file, mark anything you didn't verify, then run `relay.sh release --agent <your name> --status review --note "..."`. It adds the log row and clears your claim.
- Never edit or delete an earlier row in `handoff/work-log.md`. Corrections are new rows. Where the log and a task file disagree, the task file wins.
- Commit only your own work, in separate local commits, by naming the files (`git commit -m "..." -- <files>`). End each commit message with `Agent: <your name>`. Never push unless the user asks.
