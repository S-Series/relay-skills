# relay

relay helps Claude Code agents hand work to each other without stepping on each other's files. It has three skills.

| Skill | What it does |
|---|---|
| `handoff` | Writes a handoff file so the next session can pick up where you stopped. With several agents, it also sets each agent's role and path boundaries. |
| `commit` | Splits your changes into local commits, keeps handoff files in their own commit, and marks every commit with the agent that made it. It never pushes. |
| `handoff-compress` | Shrinks a handoff file that keeps growing. Old history moves to an archive file, and the live file keeps only what is true now and what is still open. |

## Install

```bash
claude plugin marketplace add S-Series/relay-skills
claude plugin install relay@relay --scope user
```

Add `--scope project` instead to install it for one repository only.

## Working alone

Run `/relay:commit` when you have changes to save, and `/relay:handoff` when you stop for the day. When a handoff file gets long, `/relay:handoff-compress` moves the old history to an archive. You get one handoff file per topic in `handoff/`, and your commits stay small and separate.

## Working with several agents

Agents get in each other's way when two of them edit the same file or commit each other's changes. relay avoids that with three rules.

1. **One plan, written by the lead.** `handoff/<topic>/plan.md` lists each agent, its role, the paths it owns, the paths it may only read, and the paths nobody touches. Every path has one owner.
2. **One file per agent.** Each agent writes only `handoff/<topic>/<agent>.md`. Nobody edits anyone else's file, so there are no merge conflicts in the handoff itself.
3. **Commits carry a name.** `/relay:commit` stages only files inside the agent's own paths and ends each commit message with `Agent: <name>`. Files that belong to someone else stay untouched, and the report names their owner.

A typical run:

1. The lead writes `plan.md` with `/relay:handoff`.
2. Each agent does its part and commits with `/relay:commit`.
3. If an agent needs a change in someone else's paths, it writes the request in its own file instead of making the change.
4. Anyone can see who did what with `git log --grep='^Agent: backend'`, or by reading the Done section of each agent's file.

## Update or remove

```bash
claude plugin marketplace update relay
claude plugin uninstall relay@relay
```

## Good to know

- `commit` never pushes. To enforce that, add a PreToolUse hook that blocks `git push`.
- Path boundaries are instructions to the agents, not file permissions. A careless agent can still edit a file it doesn't own, so check the report.
- The skills are plain Markdown. Read them before you use them, and change anything that doesn't fit your team.

## License

MIT. See LICENSE.
