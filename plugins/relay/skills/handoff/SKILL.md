---
name: handoff
description: Write or update a handoff file so the next session or agent can pick up the work. Supports several agents working at once, each with its own file and path boundaries. Use when the user says handoff, wrap up, hand over, save progress, or assign agent roles.
---

# handoff

Write a short, factual handoff so a fresh session can continue without rediscovering anything. The `commit` skill in this plugin reads and updates the same files.

## Rules

- Record only what you checked in this session: files you read, commands you ran, test results. Mark everything else as unverified.
- Never paste secrets, tokens or personal data.
- Don't change code while writing a handoff. Write handoff files only.
- Keep it short. Someone should understand the state in a minute.

## Pick a mode

- **Solo** (one agent): one file, `handoff/YYYY-MM-DD-<topic>.md`. If the topic already has a file, update it and add a line to its Log.
- **Multi-agent** (two or more agents on the same repo): one folder per topic, `handoff/<topic>/`.
  - `plan.md` belongs to the lead agent (or the user). It holds the goal, the role table and the boundaries.
  - `<agent>.md` belongs to one agent. Each agent writes only its own file, so two agents never edit the same file.

If you can't tell which mode applies, ask who else is working on the repo.

## Know who you are

Use the agent name the user or lead gave you (for example `ui`, `backend`, `tests`). If nobody gave you one, ask. Use `solo` only when you are the only agent.

## Boundaries (multi-agent)

The lead writes the boundaries in `plan.md` before work starts. Every agent follows them.

- **Owns**: paths this agent may edit. One owner per path. No overlaps.
- **Reads only**: paths this agent may read but must not edit.
- **Off limits**: paths nobody touches without the lead's say-so (lockfiles, CI config, shared types).

If you need a change outside your paths, don't make it. Write it under "Requests to other agents" in your own file and name the owner. If the boundaries are missing or two agents claim the same path, stop and ask the lead.

## Steps

1. Gather state: `git status`, `git log --oneline -10`, current branch, unpushed commits (`git log @{upstream}..HEAD --oneline` when an upstream exists), and TASKS.md if there is one.
2. Read the existing handoff for this topic. Update it rather than starting over. In multi-agent mode, also read `plan.md` and skim the other agents' files so you don't repeat or contradict them.
3. Write your file from the template below. In multi-agent mode, touch only your own file.
4. Tell the user the path and summarize it in three lines.
5. Don't commit. Suggest `/relay:commit`, which commits handoff files separately from code.
6. If the file has grown past about 150 lines, suggest `/relay:handoff-compress`.

## plan.md template (multi-agent, lead only)

```markdown
# Plan: <topic> (<YYYY-MM-DD>)

## Goal
One or two sentences.

## Roles and boundaries
| Agent | Role | Owns | Reads only | Status |
|---|---|---|---|---|
| ui | Build the settings screen | src/ui/** | src/api/** | in progress |
| backend | Add the settings endpoint | src/api/** | src/ui/** | done |

## Off limits
- package-lock.json, .github/**, src/types/shared.ts

## Handover order
1. backend finishes the endpoint, then ui wires it up.

## Open decisions
- Who decides, and by when.
```

## Agent file template (`<agent>.md`, or the solo file)

```markdown
# Handoff: <topic> / <agent> (<YYYY-MM-DD>)

## Role
What I was asked to do. My paths (Owns / Reads only).

## Done
- What changed, with commit hashes once they exist.

## In progress
- The exact stopping point.

## Next steps
- [ ] Concrete steps, each with the file or command involved.

## Requests to other agents
- To <agent>: what I need, and which file or path it concerns.

## Needs the user
- Decisions or manual checks still open.

## Git state
- Uncommitted changes (mine only):
- Unpushed commits (mine only):

## Verification
- Commands run and results.
- Not verified:

## Gotchas
- Environment problems, known failing tests, things not to touch.

## Log
- YYYY-MM-DD <agent>: what changed in this file
```
