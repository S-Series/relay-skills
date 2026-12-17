# relay (Codex)

> **relay has one branch per agent.** You are on the `codex` branch. Using a different agent? Switch branch: [Claude Code](https://github.com/S-Series/relay-skills/tree/claude) · **Codex** (this branch) · [Gemini CLI](https://github.com/S-Series/relay-skills/tree/gemini).

[한국어 README](README.ko.md)

relay helps several AI agents work in one repository without losing track of who did what. This branch is the Codex version.

| Skill | What it does |
|---|---|
| `handoff` | Keeps one file per task in `handoff/`, plus a shared work log. Sets up the folder if it doesn't exist. |
| `commit` | Splits your changes into local commits, marks each with the agent that made it, and records the commits in the task file and work log. It never pushes. |
| `handoff-compress` | Moves old history out of long handoff files into archive files. Nothing is deleted. |

## Install

Codex reads skills from `.agents/skills`. Put the three skill folders there.

For all your projects (macOS/Linux):

```bash
git clone --branch codex https://github.com/S-Series/relay-skills.git
mkdir -p ~/.agents/skills && cp -r relay-skills/skills/* ~/.agents/skills/
```

For all your projects (Windows PowerShell):

```powershell
git clone --branch codex https://github.com/S-Series/relay-skills.git
New-Item -ItemType Directory -Force "$env:USERPROFILE\.agents\skills" | Out-Null
Copy-Item -Recurse .\relay-skills\skills\* "$env:USERPROFILE\.agents\skills\"
```

For one repository only, copy the folders into `<your-repo>/.agents/skills/` instead.

Codex picks up new skills on its own. If they don't show up, restart Codex.

Then add the contents of [AGENTS.snippet.md](AGENTS.snippet.md) to your repository's `AGENTS.md`, so every session knows the handoff rules without loading a skill.

## Use

Ask Codex by name, for example "use the handoff skill to start a task called storm-gauge", "use the commit skill", or "use the handoff-compress skill".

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
- This branch was written from the Claude Code version and has not been run in Codex yet. Report problems as issues.

## License

MIT. See LICENSE.
