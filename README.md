<h1 align="center">relay</h1>

<p align="center"><b>Hand work between AI agents without losing track of who did what.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/version-0.4.0-6f42c1" alt="version 0.4.0">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/S-Series/relay-skills?color=orange" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/for-Claude%20Code-d97757" alt="for Claude Code">
  <a href="https://github.com/S-Series/relay-skills/stargazers"><img src="https://img.shields.io/github/stars/S-Series/relay-skills?style=social" alt="Stars"></a>
</p>

<p align="center"><b>English</b> · <a href="README.ko.md">한국어</a></p>

<p align="center">relay has one branch per agent: <b>Claude Code</b> (this branch, <code>main</code>) · <a href="https://github.com/S-Series/relay-skills/tree/codex">Codex</a> (<code>codex</code>) · <a href="https://github.com/S-Series/relay-skills/tree/gemini">Gemini CLI</a> (<code>gemini</code>)</p>

relay is a small set of skills for repositories where more than one AI agent works. Each task gets its own file with an owner and a status. One shared log records who did what. A new session reads the `handoff/` folder first and skips the full-project scan.

This is the **Claude Code** version.

<p align="center">
  <img src="resources/relay.png" alt="Three animal agents working at one table" width="900">
  <br><sub>Image generated with Astra 6.3.</sub>
</p>

## The five skills

| Skill | What it does |
|---|---|
| `handoff` | Keeps one file per task in `handoff/`, plus a shared work log. An agent claims a task and its files when it starts and releases them when it finishes. |
| `commit` | Splits your changes into local commits, marks each with the agent that made it, and records the commits in the task file and work log. It never pushes. |
| `handoff-compress` | Moves finished tasks and their log rows into `handoff/archive/`, which agents don't read. Nothing is deleted. |
| `hook-enable` | Turns the hooks on: a short digest at session start, a check before edits, automatic release at session end. |
| `hook-disable` | Turns them off. Nothing runs and nothing is read. |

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

```bash
claude plugin marketplace add S-Series/relay-skills
claude plugin install relay@relay --scope user
```

Add `--scope project` instead to install it for one repository only. Restart Claude Code after installing.

Skills are namespaced by the plugin: `/relay:handoff`, `/relay:commit`, `/relay:handoff-compress`, `/relay:hook-enable`, `/relay:hook-disable`.

To update or remove:

```bash
claude plugin marketplace update relay
claude plugin uninstall relay@relay
```

## Use

When you start a task or stop for the day, run `/relay:handoff`. When you have changes to save, run `/relay:commit`. When `work-log.md` gets long, run `/relay:handoff-compress`. To have agents coordinate by themselves, run `/relay:hook-enable`.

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

## Hooks (optional, Claude Code only)

Turn them on with `/relay:hook-enable` and off with `/relay:hook-disable`. They are off until you do. While they are off, nothing runs and nothing is read.

While they are on:

| When | What happens | Cost |
|---|---|---|
| Session start | A short digest of open work is added: who holds which task, which files, and the newest log rows. | One block, about 300 to 700 characters. |
| Before an edit | If another agent holds that file, you are asked to confirm. If you hold no task yet, you get a one-line reminder, once per session. | Nothing in the normal case. |
| After an edit | The file is added to your task's list of touched files. | Nothing. |
| Session end | Your claim is released. If you edited files and logged nothing, one automatic row is added to `work-log.md`. | Nothing. |

Claims are stored in the repository's git folder (`.git/relay/`), so every worktree sees them and `git status` stays clean. A claim with no activity for six hours is shown as stale.

**What it saves.** Measured on a real project's `handoff/` folder (58 files, 264,467 characters, 110 log rows): the digest is 327 characters with no open claims and 671 with three. Reading the whole folder is 264,467. The digest also tells the agent not to read `archive/`, so finished work costs nothing. Counts are characters; tokens depend on language.

**What it costs.** Each hook starts a process. On Windows with Git Bash the edit hooks take about 100 ms each and the session-start digest about 1.2 s once. The digest is added to every new, resumed, cleared or compacted session, so on a small repository with one agent it can cost more than it saves. Turn the hooks off there.

## Use with other agents

Each agent has its own branch, because each one installs skills in its own way.

| Agent | Branch | Install |
|---|---|---|
| Claude Code | [`main`](https://github.com/S-Series/relay-skills/tree/main) | `claude plugin marketplace add S-Series/relay-skills` |
| Codex | [`codex`](https://github.com/S-Series/relay-skills/tree/codex) | copy `skills/*` to `~/.agents/skills/` (see that branch) |
| Gemini CLI | [`gemini`](https://github.com/S-Series/relay-skills/tree/gemini) | `gemini extensions install https://github.com/S-Series/relay-skills --ref gemini` |

Any other agent that reads a rules file can follow the same handoff rules. Paste the text of [`AGENTS.snippet.md`](https://github.com/S-Series/relay-skills/blob/codex/AGENTS.snippet.md) into its instructions. This has not been tried with other agents.

## Notes

- Task ownership is an advisory check, not a file permission. With the hooks on, an edit to a held file asks you first, and you can approve it. Without them it is only an instruction to the agents. Read the commit report.
- The `commit` skill never pushes. To enforce that, add a PreToolUse hook that blocks `git push`.
- The skills are plain Markdown. Read them before you use them, and change anything that doesn't fit your team.

## License

MIT. See [LICENSE](LICENSE).
