# relay (Codex)

> **relay는 에이전트마다 브랜치가 하나씩 있습니다.** 지금 `codex` 브랜치를 보고 있습니다. 다른 에이전트를 쓴다면 브랜치를 바꿔 주세요: [Claude Code](https://github.com/S-Series/relay-skills/blob/claude/README.ko.md) · **Codex** (현재 브랜치) · [Gemini CLI](https://github.com/S-Series/relay-skills/blob/gemini/README.ko.md).

[English README](README.md)

relay는 여러 AI 에이전트가 한 저장소에서 누가 무엇을 했는지 놓치지 않도록 돕습니다. 이 문서는 Codex 버전입니다.

| 스킬 | 하는 일 |
|---|---|
| `handoff` | 작업마다 파일 하나를 `handoff/`에 두고, 공용 작업 기록을 함께 남깁니다. 폴더가 없으면 만들어 줍니다. |
| `commit` | 변경을 로컬 커밋으로 나누고, 커밋마다 만든 에이전트를 표시하고, 커밋 내용을 작업 파일과 작업 기록에 남깁니다. push는 하지 않습니다. |
| `handoff-compress` | 길어진 handoff 파일의 오래된 기록을 보관 파일로 옮깁니다. 지우는 내용은 없습니다. |

## 설치

Codex는 `.agents/skills`에서 스킬을 읽습니다. 스킬 폴더 세 개를 그 안에 넣으세요.

모든 프로젝트에 적용 (macOS/Linux):

```bash
git clone --branch codex https://github.com/S-Series/relay-skills.git
mkdir -p ~/.agents/skills && cp -r relay-skills/skills/* ~/.agents/skills/
```

모든 프로젝트에 적용 (Windows PowerShell):

```powershell
git clone --branch codex https://github.com/S-Series/relay-skills.git
New-Item -ItemType Directory -Force "$env:USERPROFILE\.agents\skills" | Out-Null
Copy-Item -Recurse .\relay-skills\skills\* "$env:USERPROFILE\.agents\skills\"
```

한 저장소에만 적용하려면 폴더를 `<저장소>/.agents/skills/`에 복사하세요.

Codex는 새 스킬을 자동으로 인식합니다. 보이지 않으면 Codex를 다시 시작하세요.

그다음 [AGENTS.snippet.md](AGENTS.snippet.md)의 내용을 저장소의 `AGENTS.md`에 추가하세요. 스킬을 따로 불러오지 않아도 모든 세션이 handoff 규칙을 알게 됩니다.

## 사용

Codex에게 이름으로 요청하세요. 예: "handoff 스킬로 storm-gauge 작업을 시작해 줘", "commit 스킬을 써 줘", "handoff-compress 스킬을 써 줘".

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

## 알아 둘 점

- 작업 담당자 규칙은 에이전트에게 주는 지침이지 파일 권한이 아닙니다. 커밋 리포트를 확인하세요.
- 스킬은 평범한 Markdown 파일입니다. 쓰기 전에 읽어 보세요.
- 이 브랜치는 Claude Code 버전을 바탕으로 만들었고 아직 Codex에서 실행해 보지 않았습니다. 문제가 있으면 이슈로 알려 주세요.

## 라이선스

MIT. LICENSE를 확인하세요.
