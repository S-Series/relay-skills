<h1 align="center">relay</h1>

<p align="center"><b>AI 에이전트끼리 누가 무엇을 했는지 놓치지 않고 작업을 넘깁니다.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/version-0.3.0-6f42c1" alt="version 0.3.0">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/S-Series/relay-skills?color=orange" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/for-Claude%20Code-d97757" alt="for Claude Code">
  <a href="https://github.com/S-Series/relay-skills/stargazers"><img src="https://img.shields.io/github/stars/S-Series/relay-skills?style=social" alt="Stars"></a>
</p>

<p align="center"><a href="README.md">English</a> · <b>한국어</b></p>

<p align="center">relay는 에이전트마다 브랜치가 하나씩 있습니다: <b>Claude Code</b> (현재 브랜치, <code>main</code>) · <a href="https://github.com/S-Series/relay-skills/blob/codex/README.ko.md">Codex</a> (<code>codex</code>) · <a href="https://github.com/S-Series/relay-skills/blob/gemini/README.ko.md">Gemini CLI</a> (<code>gemini</code>)</p>

relay는 AI 에이전트가 둘 이상 일하는 저장소를 위한 작은 스킬 모음입니다. 작업마다 담당자와 상태가 적힌 파일이 하나씩 생기고, 누가 무엇을 했는지는 공용 기록 하나에 남습니다. 새 세션은 `handoff/` 폴더를 먼저 읽고 프로젝트 전체를 훑지 않습니다.

이 문서는 **Claude Code** 버전입니다.

<p align="center">
  <img src="resources/relay.png" alt="한 탁자에서 함께 일하는 세 마리 에이전트" width="900">
  <br><sub>이미지는 Astra 6.3으로 생성했습니다.</sub>
</p>

## 스킬 세 가지

| 스킬 | 하는 일 |
|---|---|
| `handoff` | 작업마다 파일 하나를 `handoff/`에 두고, 공용 작업 기록을 함께 남깁니다. 폴더가 없으면 만들어 줍니다. |
| `commit` | 변경을 로컬 커밋으로 나누고, 커밋마다 만든 에이전트를 표시하고, 커밋 내용을 작업 파일과 작업 기록에 남깁니다. push는 하지 않습니다. |
| `handoff-compress` | 길어진 handoff 파일의 오래된 기록을 보관 파일로 옮깁니다. 지우는 내용은 없습니다. |

## Before / after

상황: **어제 Claude Code가 시작한 작업을 Codex가 이어받습니다.**

<table>
<tr>
<th align="left" width="50%">relay 없이</th>
<th align="left" width="50%">relay와 함께</th>
</tr>
<tr valign="top">
<td>

- 저장소를 훑어 가며 어디까지 됐는지 짐작합니다.
- 다른 에이전트가 고치던 파일인지 알 수 없습니다.
- 작업 트리에 있는 변경을 전부 커밋합니다.
- 메모는 채팅에만 있어서 세션이 끝나면 사라집니다.

</td>
<td>

- `current-state.md`, `work-log.md`의 끝부분, 작업 파일 하나를 읽습니다.
- `owner`와 `status`를 봅니다. 남이 `in-progress`로 잡은 작업은 건드리지 않습니다.
- 자기 파일만 커밋하고 `Agent: codex`를 붙입니다.
- Done, Next, Blockers와 "미확인" 항목이 작업 파일에 남습니다.

</td>
</tr>
</table>

토큰 절감량은 측정하지 않았습니다. 달라지는 것은 시작점입니다. 저장소를 훑는 대신 작은 파일 몇 개를 읽습니다.

### 이런 모습입니다

작업 파일 `handoff/storm-gauge-bar.md` (예시):

```markdown
---
owner: claude
status: review
branch: main
updated: 2026-12-17
---

# 폭풍 게이지 바

플레이 화면에 폭풍 게이지를 바 형태로 보여 준다.

## Done

- StormGaugeBar를 추가하고 게임 씬에 연결했다 (abc1234).

## Next

- [ ] 에디터에서 바를 직접 플레이해 확인한다. 아직 미확인.

## Blockers

- 없음
```

`handoff/work-log.md` 끝에 추가되는 행:

```md
| 2026-12-17 | claude · 게임 시스템 | [폭풍 게이지 바](storm-gauge-bar.md) | review | 바 추가, 플레이 확인은 아직 |
```

## 설치

```bash
claude plugin marketplace add S-Series/relay-skills
claude plugin install relay@relay --scope user
```

한 저장소에만 설치하려면 `--scope project`를 쓰세요. 설치한 뒤에는 Claude Code를 다시 시작합니다.

스킬 이름 앞에는 플러그인 이름이 붙습니다: `/relay:handoff`, `/relay:commit`, `/relay:handoff-compress`.

업데이트와 삭제:

```bash
claude plugin marketplace update relay
claude plugin uninstall relay@relay
```

## 사용

작업을 시작하거나 하루를 마칠 때 `/relay:handoff`를, 저장할 변경이 있을 때 `/relay:commit`을 실행합니다. handoff 파일이 길어지면 `/relay:handoff-compress`를 실행합니다.

## handoff 폴더는 이렇게 동작합니다

```
handoff/
  README.md         폴더 사용법
  _TEMPLATE.md      새 작업을 만들 때 복사하는 틀
  current-state.md  새 세션이 가장 먼저 읽는 요약
  work-log.md       누가 무엇을 했는지 쌓아 가는 표
  <slug>.md         작업 하나당 파일 하나 (예: storm-gauge.md)
```

- 작업 하나가 파일 하나입니다. 맨 위에 담당자, 상태, 브랜치, 마지막 갱신일이 있습니다.
- 상태는 `todo`, `in-progress`, `review`, `done` 순서로 가고, 중간에 `blocked`가 될 수 있습니다. 사용자가 확인하고 커밋해야만 `done`이 됩니다.
- 작업을 시작하거나 담당자·상태가 바뀔 때마다 `work-log.md`에 한 줄을 추가합니다. 이전 행은 고치지 않고, 틀렸으면 정정 행을 덧붙입니다. 기록과 작업 파일이 다르면 작업 파일이 우선입니다.
- 파일 이름에 날짜를 넣지 않습니다. 날짜는 작업 파일의 맨 위와 작업 기록에 있어서, 작업 하나가 처음부터 끝까지 파일 하나로 이어집니다.
- 에이전트는 멈출 때 Done, Next, Blockers를 채우고 확인하지 못한 것을 적습니다.

## 에이전트 여러 명이 함께 일할 때

두 에이전트가 같은 파일을 고치거나, 한 에이전트가 다른 에이전트가 아직 작업 중인 변경을 커밋하면 서로 방해가 됩니다. relay는 네 가지 규칙으로 이를 막습니다.

1. **작업의 담당자는 한 명입니다.** 다른 에이전트의 `in-progress` 작업을 보면 그 파일과 브랜치를 건드리지 않고 사용자에게 묻습니다.
2. **모두 같은 곳을 읽습니다.** 새 세션은 `handoff/`를 먼저 읽고, 저장소 전체를 훑지 않습니다.
3. **병렬 작업은 worktree를 씁니다.** 각 worktree는 자기 행만 추가하고, 병합하면 양쪽 기록이 모두 남습니다.
4. **커밋에 이름이 남습니다.** `commit` 스킬은 에이전트 자신의 파일만 stage하고, 커밋 메시지 끝에 `Agent: <이름>`을 붙입니다. 다른 작업의 파일은 건드리지 않고, 리포트에 담당자를 적습니다.

누가 무엇을 했는지는 `git log --grep='^Agent: codex' --oneline`이나 `work-log.md` 표로 확인합니다.

## 다른 에이전트와 함께 쓰기

에이전트마다 스킬을 설치하는 방식이 달라서 브랜치를 따로 두었습니다.

| 에이전트 | 브랜치 | 설치 |
|---|---|---|
| Claude Code | [`main`](https://github.com/S-Series/relay-skills/blob/main/README.ko.md) | `claude plugin marketplace add S-Series/relay-skills` |
| Codex | [`codex`](https://github.com/S-Series/relay-skills/blob/codex/README.ko.md) | `skills/*`를 `~/.agents/skills/`에 복사 (해당 브랜치 참고) |
| Gemini CLI | [`gemini`](https://github.com/S-Series/relay-skills/blob/gemini/README.ko.md) | `gemini extensions install https://github.com/S-Series/relay-skills --ref gemini` |

규칙 파일을 읽는 다른 에이전트도 같은 handoff 규칙을 따르게 할 수 있습니다. [`AGENTS.snippet.md`](https://github.com/S-Series/relay-skills/blob/codex/AGENTS.snippet.md)의 내용을 그 에이전트의 지침에 붙여 넣으세요. 다른 에이전트로는 아직 시험해 보지 않았습니다.

## 알아 둘 점

- 작업 담당자 규칙은 에이전트에게 주는 지침이지 파일 권한이 아닙니다. 지침을 어긴 에이전트가 남의 파일을 고칠 수 있으니 커밋 리포트를 확인하세요.
- `commit` 스킬은 push하지 않습니다. 확실히 막으려면 `git push`를 차단하는 PreToolUse hook을 추가하세요.
- 스킬은 평범한 Markdown 파일입니다. 쓰기 전에 읽어 보고, 맞지 않는 부분은 고치세요.

## 라이선스

MIT. [LICENSE](LICENSE)를 확인하세요.
