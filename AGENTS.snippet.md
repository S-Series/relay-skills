## Handoff

Several agents work in this repository. Work is recorded in `handoff/`. The `handoff`, `commit` and `handoff-compress` skills (from relay) set this up; this section is the short version for the agent's always-on instructions.

- A new session reads `handoff/` first (`current-state.md`, the end of `work-log.md`, then the task file it will work on). Don't scan the rest of the repository. Open the code and docs you need when you need them.
- One task, one file: `handoff/<slug>.md`, copied from `handoff/_TEMPLATE.md`. Front matter: `owner`, `status`, `branch`, `updated`.
- Status flow: `todo -> in-progress -> review -> done`; `blocked` from and back to `in-progress`. Write `done` only after the user has checked and committed the work.
- When you start a task, or its owner or status changes, update the task file and append one row to `handoff/work-log.md`: `| date | owner · role | [task name](slug.md) | status | result and what is unverified |`.
- Never edit or delete an earlier log row. Append a correction row instead. Where the log and the task file disagree, the task file wins.
- Don't touch the files or branch of a task another agent holds as `in-progress`. Ask the user.
- In parallel work, each worktree appends only its own rows.
- When you stop, fill in Done / Next / Blockers and mark anything you didn't verify.
- Commit only your own work, in separate local commits. End each commit message with `Agent: <your name>`. Never push unless the user asks.
