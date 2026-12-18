<h1 align="center">relay</h1>

<p align="center"><b>Hand work between AI agents without losing track of who did what.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/version-0.4.0-6f42c1" alt="version 0.4.0">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/S-Series/relay-skills?color=orange" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/for-Codex-10a37f" alt="for Codex">
  <a href="https://github.com/S-Series/relay-skills/stargazers"><img src="https://img.shields.io/github/stars/S-Series/relay-skills?style=social" alt="Stars"></a>
</p>

<p align="center"><b>English</b> · <a href="README.ko.md">한국어</a></p>

<p align="center">relay has one branch per agent: <a href="https://github.com/S-Series/relay-skills/tree/main">Claude Code</a> (<code>main</code>) · <b>Codex</b> (this branch, <code>codex</code>) · <a href="https://github.com/S-Series/relay-skills/tree/gemini">Gemini CLI</a> (<code>gemini</code>)</p>

relay is a small set of skills for repositories where more than one AI agent works. Each task gets its own file with an owner and a status. One shared log records who did what. A new session reads the `handoff/` folder first and skips the full-project scan.

This is the **Codex** version.

<p align="center">
  <img src="resources/relay.png" alt="Three animal agents working at one table" width="900">
  <br><sub>Image generated with Astra 6.3.</sub>
</p>

## The three skills

| Skill | What it does |
|---|---|
| `handoff` | Keeps one file per task in `handoff/`, plus a shared work log. An agent claims a task and its files when it starts and releases them when it finishes. |
| `commit` | Splits your changes into local commits, marks each with the agent that made it, and records the commits in the task file and work log. It never pushes. |
| `handoff-compress` | Moves finished tasks and their log rows into `handoff/archive/`, which agents don't read, and clears out tasks left in review. Nothing is deleted. |

## Before / after

The situation: **Codex picks up work that Claude Code started yesterday.**

<table>
<tr>
<th align="left" width="50%">Without relay</th>
<th align="left" width="50%">With relay</th>
</tr>
<tr valign="top">
<td>

- Reads through the repository to guess what is done.
- Can't tell whether a file is half-edited by another agent.
- Commits whatever is in the working tree.
- Notes live in the chat and vanish with the session.

</td>
<td>

- Reads `current-state.md`, the end of `work-log.md`, and one task file.
- Sees `owner` and `status`. `in-progress` under someone else means hands off.
- Commits only its own files, tagged `Agent: codex`.
- Done, Next, Blockers and "not verified" stay in the task file.

</td>
</tr>
</table>

Token savings haven't been benchmarked. What changes is the starting point: a few small files instead of a repository scan.

### What it looks like

A task file, `handoff/storm-gauge-bar.md` (example):

```markdown
---
owner: claude
status: review
branch: main
updated: 2026-12-17
---

# Storm gauge bar

Show the storm gauge as a bar on the play screen.

## Done

- Added StormGaugeBar and wired it into the game scene (abc1234).

## Next

- [ ] Play-test the bar in the editor. Not verified yet.

## Blockers

- None
```

The matching row at the end of `handoff/work-log.md`:

```md
| 2026-12-17 | claude · game systems | [Storm gauge bar](storm-gauge-bar.md) | review | Bar added, not play-tested |
```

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

For one repository only, copy the folders into `<your-repo>/.agents/skills/` instead. Codex picks up new skills on its own. If they don't show up, restart Codex.

Then add the contents of [AGENTS.snippet.md](AGENTS.snippet.md) to your repository's `AGENTS.md`, so every session knows the handoff rules without loading a skill.

## Use

Ask Codex by name: "use the handoff skill to start a task called storm-gauge", "use the commit skill", "use the handoff-compress skill".

## How the handoff folder works

```
handoff/
  README.md         how to use the folder
  _TEMPLATE.md      copy this for a new task
  current-state.md  summary a new session reads first
  work-log.md       append-only table of who did what
  <slug>.md         one file per task, like storm-gauge.md
```

- A task is one file. Its front matter has the owner, the status, the branch and the last update date.
- Status runs `todo`, `in-progress`, `review`, `done`. A task can be `blocked` along the way. Only the user's check and commit makes a task `done`.
- When a task starts, or its owner or status changes, one row is appended to `work-log.md`. Earlier rows are never edited. A wrong row gets a correction row after it. If the log and a task file disagree, the task file wins.
- File names carry no dates. The date lives in the front matter and the log, so a task keeps one file from start to finish.
- When an agent stops, it fills in Done, Next and Blockers and marks what it didn't verify.

## Working with several agents

Agents get in each other's way when two of them edit the same files, or when one commits what another is still working on. relay keeps them apart with four rules.

1. **A task has one owner.** An agent that sees another agent's `in-progress` task leaves its files and branch alone and asks the user.
2. **Everyone reads the same place.** A new session reads `handoff/` first and doesn't scan the rest of the repository.
3. **Parallel work uses worktrees.** Each worktree appends only its own log rows, and a merge keeps both sides.
4. **Commits carry a name.** The `commit` skill stages only the agent's own files and ends each commit message with `Agent: <name>`. Files that belong to someone else's task stay untouched, and the report names the owner.

To see who did what: `git log --grep='^Agent: codex' --oneline`, or read the `work-log.md` table.

## Claims

An agent is identified by its name and the folder it works in. Before real work it claims a task and the files or folders it will touch; when it stops, it releases them with one log row. One agent holds one task per folder. The bookkeeping goes through one script, `relay.sh`, which ships inside the `handoff` skill.

- `claim` refuses a task or files that another agent holds, and a task file that says another agent is `in-progress`. Only the user can override that.
- `digest` prints who holds what in a few lines, so a new session does not read the folder. Measured on a real project's `handoff/` folder (58 files, 264,467 characters): 677 characters for a new session.
- `check --file <path>` says whether another agent holds a file.
- `release` adds the log row, clears the claim and lists changes nobody recorded.
- Claims are stored in the repository's git folder (`.git/relay/`), so every worktree sees them and `git status` stays clean. A claim is shown as stale after 24 hours without activity.

Codex has no hooks in this version, so nothing checks an edit by itself: the agent has to claim and check as the skills tell it to. The Claude Code version on `main` adds hooks that do this automatically. Both use the same claims, so agents see each other.

## Use with other agents

Each agent has its own branch, because each one installs skills in its own way.

| Agent | Branch | Install |
|---|---|---|
| Claude Code | [`main`](https://github.com/S-Series/relay-skills/tree/main) | `claude plugin marketplace add S-Series/relay-skills` |
| Codex | [`codex`](https://github.com/S-Series/relay-skills/tree/codex) | copy `skills/*` to `~/.agents/skills/` (see that branch) |
| Gemini CLI | [`gemini`](https://github.com/S-Series/relay-skills/tree/gemini) | `gemini extensions install https://github.com/S-Series/relay-skills --ref gemini` |

Any other agent that reads a rules file can follow the same handoff rules. Paste the text of [`AGENTS.snippet.md`](https://github.com/S-Series/relay-skills/blob/codex/AGENTS.snippet.md) into its instructions. This has not been tried with other agents.

## Notes

- Task ownership is an instruction to the agents, not a file permission. A careless agent can still edit files it doesn't own, so read the commit report.
- The `commit` skill never pushes.
- This version was adapted from the Claude Code version and has not been run in Codex yet. Please open an issue if something breaks.
- The skills are plain Markdown. Read them before you use them, and change anything that doesn't fit your team.

## License

MIT. See [LICENSE](LICENSE).
