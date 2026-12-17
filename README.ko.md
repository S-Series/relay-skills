# relay

> **relay는 에이전트마다 브랜치가 하나씩 있습니다.** 지금 `claude` 브랜치를 보고 있습니다. 다른 에이전트를 쓴다면 브랜치를 바꿔 주세요: **Claude Code** (현재 브랜치) · [Codex](https://github.com/S-Series/relay-skills/blob/codex/README.ko.md) · [Gemini CLI](https://github.com/S-Series/relay-skills/blob/gemini/README.ko.md).

[English README](README.md)

relay는 여러 AI 에이전트가 누가 무엇을 했는지 놓치지 않고 서로에게 작업을 넘기도록 돕습니다. 이 문서는 Claude Code 버전이며 `claude` 브랜치에 있습니다. `main`도 같은 내용입니다.

| 스킬 | 하는 일 |
|---|---|
| `handoff` | 작업마다 파일 하나를 `handoff/`에 두고, 공용 작업 기록을 함께 남깁니다. 폴더가 없으면 만들어 줍니다. |
| `commit` | 변경을 로컬 커밋으로 나누고, 커밋마다 만든 에이전트를 표시하고, 커밋 내용을 작업 파일과 작업 기록에 남깁니다. push는 하지 않습니다. |
| `handoff-compress` | 길어진 handoff 파일의 오래된 기록을 보관 파일로 옮깁니다. 지우는 내용은 없습니다. |

## 설치

```bash
claude plugin marketplace add S-Series/relay-skills
claude plugin install relay@relay --scope user
```

한 저장소에만 설치하려면 `--scope project`를 쓰세요.

## 사용

플러그인 스킬은 이름 앞에 `relay:`가 붙습니다: `/relay:handoff`, `/relay:commit`, `/relay:handoff-compress`.

혼자 작업할 때는 작업을 시작하거나 하루를 마칠 때 `/relay:handoff`를, 저장할 변경이 있을 때 `/relay:commit`을 실행합니다. 파일이 길어지면 `/relay:handoff-compress`로 오래된 기록을 보관 파일로 옮깁니다.

## handoff 폴더는 이렇게 동작합니다

```
handoff/
  README.md         폴더 사용법
  _TEMPLATE.md      새 작업을 만들 때 복사하는 틀
  current-state.md  새 세션이 가장 먼저 읽는 요약
  work-log.md       누가 무엇을 했는지 쌓아 가는 표
  <slug>.md         작업 하나당 파일 하나 (예: storm-gauge.md)
```

- 작업 파일의 맨 위에는 담당자(`owner`), 상태(`status`), 브랜치, 갱신일이 있습니다.
- 상태는 `todo`, `in-progress`, `review`, `done` 순서로 가고, 중간에 `blocked`가 될 수 있습니다. 사용자가 확인하고 커밋해야만 `done`이 됩니다.
- 작업을 시작하거나 담당자·상태가 바뀔 때마다 `work-log.md`에 한 줄을 추가합니다. 이전 행은 고치지 않고, 틀렸으면 정정 행을 덧붙입니다.
- 파일 이름에 날짜를 넣지 않습니다. 날짜는 작업 파일의 맨 위와 작업 기록에 있어서, 작업 하나가 처음부터 끝까지 파일 하나로 이어집니다.
- 에이전트는 멈출 때 Done, Next, Blockers를 채우고 확인하지 못한 것을 적습니다.

## 에이전트 여러 명이 함께 일할 때

두 에이전트가 같은 파일을 고치거나, 한 에이전트가 다른 에이전트가 아직 작업 중인 변경을 커밋하면 서로 방해가 됩니다. relay는 이렇게 막습니다.

1. **작업의 담당자는 한 명입니다.** 다른 에이전트의 `in-progress` 작업을 보면 그 파일과 브랜치를 건드리지 않고 사용자에게 묻습니다.
2. **모두 같은 곳을 읽습니다.** 새 세션은 `handoff/`를 먼저 읽고, 저장소 전체를 훑지 않습니다.
3. **병렬 작업은 worktree를 씁니다.** 각 worktree는 자기 행만 추가하고, 병합하면 양쪽 기록이 모두 남습니다.
4. **커밋에 이름이 남습니다.** `/relay:commit`은 에이전트 자신의 파일만 stage하고, 커밋 메시지 끝에 `Agent: <이름>`을 붙입니다. 다른 작업의 파일은 건드리지 않고, 리포트에 담당자를 적습니다.

누가 무엇을 했는지는 `git log --grep='^Agent: codex' --oneline`이나 `work-log.md` 표로 확인합니다.

## 업데이트와 삭제

```bash
claude plugin marketplace update relay
claude plugin uninstall relay@relay
```

## 알아 둘 점

- `commit`은 push하지 않습니다. 확실히 막으려면 `git push`를 차단하는 PreToolUse hook을 추가하세요.
- 작업 담당자 규칙은 에이전트에게 주는 지침이지 파일 권한이 아닙니다. 지침을 어긴 에이전트가 남의 파일을 고칠 수 있으니 커밋 리포트를 확인하세요.
- 스킬은 평범한 Markdown 파일입니다. 쓰기 전에 읽어 보고, 맞지 않는 부분은 고치세요.

## 라이선스

MIT. LICENSE를 확인하세요.
