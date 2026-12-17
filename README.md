# relay (Gemini CLI)

> **relay has one branch per agent.** You are on the `gemini` branch. Using a different agent? Switch branch: [Claude Code](https://github.com/S-Series/relay-skills/tree/claude) · [Codex](https://github.com/S-Series/relay-skills/tree/codex) · **Gemini CLI** (this branch).

[한국어 README](README.ko.md)

relay helps several AI agents work in one repository without losing track of who did what. This branch is the Gemini CLI version.

| Skill | What it does |
|---|---|
| `handoff` | Keeps one file per task in `handoff/`, plus a shared work log. Sets up the folder if it doesn't exist. |
| `commit` | Splits your changes into local commits, marks each with the agent that made it, and records the commits in the task file and work log. It never pushes. |
| `handoff-compress` | Moves old history out of long handoff files into archive files. Nothing is deleted. |

## Install

relay is a Gemini CLI extension. Install it from this branch:

```bash
gemini extensions install https://github.com/S-Series/relay-skills --ref gemini
```

Restart Gemini CLI, then check that the skills loaded:

```
/skills list
```

If they don't appear, run `/skills reload` and list them again.

## Use

Ask Gemini by name, for example "use the handoff skill to start a task called storm-gauge", "use the commit skill", or "use the handoff-compress skill".

For rules that apply to every session without loading a skill, add a short Handoff section to your repository's `GEMINI.md`. The `codex` branch has a ready-made one in `AGENTS.snippet.md`; the text works for any agent.

## How the handoff folder works

```
handoff/
  README.md         how to use the folder
  _TEMPLATE.md      copy this for a new task
  current-state.md  summary a new session reads first
  work-log.md       append-only table of who did what
  <slug>.md         one file per task, like storm-gauge.md
```

A task is one file with an owner, a status, a branch and a date. Whenever a task starts or its owner or status changes, one row is appended to `work-log.md`. Earlier rows are never edited. Only the user's check and commit makes a task `done`. The full rules are in the `handoff` skill.

## Good to know

- Task ownership is an instruction to the agents, not a file permission. Check the commit report.
- The skills are plain Markdown. Read them before you use them.
- This branch was written from the Claude Code version and has not been run in Gemini CLI yet. Report problems as issues.

## License

MIT. See LICENSE.
