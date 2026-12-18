<h1 align="center">relay</h1>

<p align="center"><b>AI 에이전트끼리 누가 무엇을 했는지 놓치지 않고 작업을 넘깁니다.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/version-0.4.0-6f42c1" alt="version 0.4.0">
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

## 스킬 다섯 가지

| 스킬 | 하는 일 |
|---|---|
| `handoff` | 작업마다 파일 하나를 `handoff/`에 두고, 공용 작업 기록을 함께 남깁니다. 에이전트는 시작할 때 작업과 파일을 잡고, 끝나면 풉니다. |
| `commit` | 변경을 로컬 커밋으로 나누고, 커밋마다 만든 에이전트를 표시하고, 커밋 내용을 작업 파일과 작업 기록에 남깁니다. push는 하지 않습니다. |
| `handoff-compress` | 끝난 작업과 그 기록을 에이전트가 읽지 않는 `handoff/archive/`로 옮깁니다. 지우는 내용은 없습니다. |
| `hook-enable` | hook을 켭니다. 세션 시작 요약, 편집 전 확인, 세션 종료 때 자동 해제가 켜집니다. |
| `hook-disable` | hook을 끕니다. 아무것도 실행되거나 읽히지 않습니다. |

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

스킬 이름 앞에는 플러그인 이름이 붙습니다: `/relay:handoff`, `/relay:commit`, `/relay:handoff-compress`, `/relay:hook-enable`, `/relay:hook-disable`.

업데이트와 삭제:

```bash
claude plugin marketplace update relay
claude plugin uninstall relay@relay
```

## 사용

작업을 시작하거나 하루를 마칠 때 `/relay:handoff`를, 저장할 변경이 있을 때 `/relay:commit`을 실행합니다. 작업 기록이 길어지면 `/relay:handoff-compress`를, 에이전트끼리 알아서 조율하게 하려면 `/relay:hook-enable`을 실행합니다.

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

## Hook (선택, Claude Code 전용)

`/relay:hook-enable`로 켜고 `/relay:hook-disable`로 끕니다. 켜기 전에는 꺼져 있고, 꺼져 있으면 아무것도 실행되거나 읽히지 않습니다.

켜져 있는 동안:

| 시점 | 하는 일 | 비용 |
|---|---|---|
| 세션 시작 | 진행 중인 작업 요약이 추가됩니다. 누가 어떤 작업과 파일을 잡고 있는지, 새로 생긴 기록 몇 줄입니다. | 300~700자 한 덩어리 |
| 편집 전 | 다른 에이전트가 잡은 파일이면 사용자에게 확인을 묻습니다. 아직 작업을 잡지 않았다면 세션당 한 번 한 줄로 알려 줍니다. | 평소에는 0 |
| 편집 후 | 편집한 파일이 내 작업의 수정 파일 목록에 추가됩니다. | 0 |
| 세션 종료 | 내 점유가 풀립니다. 파일을 고쳤는데 기록을 남기지 않았다면 `work-log.md`에 자동으로 한 줄이 추가됩니다. | 0 |

점유 정보는 저장소의 git 폴더(`.git/relay/`)에 저장되므로 모든 worktree가 함께 보고, `git status`는 깨끗하게 유지됩니다. 6시간 동안 활동이 없는 점유는 오래된 것으로 표시됩니다.

**아끼는 양.** 실제 프로젝트의 `handoff/` 폴더(파일 58개, 264,467자, 기록 110행)로 측정했습니다. 점유가 없을 때 요약은 327자, 세 개일 때 671자입니다. 폴더 전체를 읽으면 264,467자입니다. 요약은 `archive/`를 읽지 말라고 알려 주므로 끝난 작업은 비용이 들지 않습니다. 글자 수 기준이며 토큰 수는 언어에 따라 다릅니다.

**드는 비용.** hook마다 프로세스가 하나 뜹니다. Windows의 Git Bash에서 편집 hook은 약 100ms, 세션 시작 요약은 한 번에 약 1.2초입니다. 요약은 새 세션, 재개, clear, compact 때마다 들어가므로, 에이전트 하나가 쓰는 작은 저장소에서는 아끼는 것보다 더 들 수 있습니다. 그런 곳에서는 끄세요.

## 다른 에이전트와 함께 쓰기

에이전트마다 스킬을 설치하는 방식이 달라서 브랜치를 따로 두었습니다.

| 에이전트 | 브랜치 | 설치 |
|---|---|---|
| Claude Code | [`main`](https://github.com/S-Series/relay-skills/blob/main/README.ko.md) | `claude plugin marketplace add S-Series/relay-skills` |
| Codex | [`codex`](https://github.com/S-Series/relay-skills/blob/codex/README.ko.md) | `skills/*`를 `~/.agents/skills/`에 복사 (해당 브랜치 참고) |
| Gemini CLI | [`gemini`](https://github.com/S-Series/relay-skills/blob/gemini/README.ko.md) | `gemini extensions install https://github.com/S-Series/relay-skills --ref gemini` |

규칙 파일을 읽는 다른 에이전트도 같은 handoff 규칙을 따르게 할 수 있습니다. [`AGENTS.snippet.md`](https://github.com/S-Series/relay-skills/blob/codex/AGENTS.snippet.md)의 내용을 그 에이전트의 지침에 붙여 넣으세요. 다른 에이전트로는 아직 시험해 보지 않았습니다.

## 알아 둘 점

- 작업 담당자 규칙은 권고일 뿐 파일 권한이 아닙니다. hook을 켜면 점유된 파일을 고치려 할 때 먼저 확인을 묻고, 사용자가 허용할 수 있습니다. 끄면 에이전트에게 주는 지침일 뿐이니 커밋 리포트를 확인하세요.
- `commit` 스킬은 push하지 않습니다. 확실히 막으려면 `git push`를 차단하는 PreToolUse hook을 추가하세요.
- 스킬은 평범한 Markdown 파일입니다. 쓰기 전에 읽어 보고, 맞지 않는 부분은 고치세요.

## 라이선스

MIT. [LICENSE](LICENSE)를 확인하세요.
