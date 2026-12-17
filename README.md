# relay

> **relay has one branch per agent.** You are on the `claude` branch. Using a different agent? Switch branch: **Claude Code** (this branch) · [Codex](https://github.com/S-Series/relay-skills/tree/codex) · [Gemini CLI](https://github.com/S-Series/relay-skills/tree/gemini).

[한국어 README](README.ko.md)

relay helps AI agents hand work to each other without losing track of who did what. This is the Claude Code version. It lives on the `claude` branch, and `main` is the same. It has three skills.

| Agent | Branch | Install |
|---|---|---|
| Claude Code | [`claude`](https://github.com/S-Series/relay-skills/tree/claude) (same as `main`) | `claude plugin marketplace add S-Series/relay-skills` |
| Codex | [`codex`](https://github.com/S-Series/relay-skills/tree/codex) | see that branch's README |
| Gemini CLI | [`gemini`](https://github.com/S-Series/relay-skills/tree/gemini) | `gemini extensions install https://github.com/S-Series/relay-skills --ref gemini` |

| Skill | What it does |
|---|---|
| `handoff` | Keeps one file per task in `handoff/`, plus a shared work log. Sets up the folder if it doesn't exist. |
| `commit` | Splits your changes into local commits, marks each with the agent that made it, and records the commits in the task file and work log. It never pushes. |
| `handoff-compress` | Moves old history out of long handoff files into archive files. Nothing is deleted. |

## Install

```bash
claude plugin marketplace add S-Series/relay-skills
claude plugin install relay@relay --scope user
```

Add `--scope project` instead to install it for one repository only.

## How the handoff folder works

```
handoff/
  README.md         how to use the folder
  _TEMPLATE.md      copy this for a new task
  current-state.md  summary a new session reads first
  work-log.md       append-only table of who did what
  <slug>.md         one file per task, like storm-gauge.md
```

- A task is one file. Its front matter says who owns it (`owner`), how far it is (`status`), which branch it lives on and when it last changed.
- Status runs `todo`, `in-progress`, `review`, `done`. A task can be `blocked` along the way. Only the user's check and commit makes a task `done`.
- Whenever a task starts, or its owner or status changes, the agent appends one row to `work-log.md`. Earlier rows are never edited. A wrong row gets a correction row after it.
- File names carry no dates. The date lives in the front matter and the log, so a task keeps one file from start to finish.
- When an agent stops, it fills in Done, Next and Blockers and marks what it didn't verify.

## Working alone

Run `/relay:handoff` when you start a task or stop for the day, and `/relay:commit` when you have changes to save. When a file gets long, `/relay:handoff-compress` moves the old history to an archive.

## Working with several agents

Agents get in each other's way when two of them edit the same files, or when one commits what another is still working on. relay avoids that with a few rules.

1. **A task has one owner.** An agent that sees another agent's `in-progress` task leaves its files and branch alone and asks the user.
2. **Everyone reads the same place.** A new session reads `handoff/` first and doesn't scan the rest of the repository.
3. **Parallel work uses worktrees.** Each worktree appends only its own log rows, and a merge keeps both sides.
4. **Commits carry a name.** `/relay:commit` stages only the agent's own files and ends each commit message with `Agent: <name>`. Files that belong to someone else's task stay untouched, and the report names the owner.

To see who did what: `git log --grep='^Agent: codex' --oneline`, or read the `work-log.md` table.

## Update or remove

```bash
claude plugin marketplace update relay
claude plugin uninstall relay@relay
```

## Good to know

- `commit` never pushes. To enforce that, add a PreToolUse hook that blocks `git push`.
- Task ownership is an instruction to the agents, not a file permission. A careless agent can still edit files it doesn't own, so check the commit report.
- The skills are plain Markdown. Read them before you use them, and change anything that doesn't fit your team.

## License

MIT. See LICENSE.
