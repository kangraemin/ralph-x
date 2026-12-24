# Ralph-X

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[English](README.md)

여러 번 반복해야 하는 일을 맡기는 플러그인이에요. AI 코딩 도구 [Claude Code](https://docs.anthropic.com/en/docs/claude-code)에 설치해서 써요. 할 일, 단계, 끝나는 조건을 짧은 대화로 정하면 스크립트를 만들어 바로 실행해요. 스크립트는 체크리스트가 끝나거나 정한 횟수를 채울 때까지 단계를 반복해요.

```
/ralph-x

작업?        →  Kaggle 점수 개선
스텝?        →  분석 (/browse) → 개발 → 검증
반복 횟수?   →  15
완료 조건?   →  CV 점수가 기준보다 높음, 제출 파일 생성
```

## 설치

```bash
claude plugin marketplace add kangraemin/ralph-x
claude plugin install ralph-x@ralph-x
```

설치한 뒤 Claude Code에서 `/ralph-x`를 입력하세요. `/update-ralph-x`는 새 버전이 있는지 확인해요.

## 물어보는 것

| 질문 | 선택지 |
|---|---|
| 실행 방식 | 백그라운드 스크립트(기본) 또는 지금 대화에서 직접 |
| 단계 | Quick(한 단계), Standard(분석, 개발, 검증), Thorough(분석, 설계, 개발, 리뷰, 테스트), Custom, 저장한 프리셋 |
| 단계별 스킬 (Custom) | `/browse`, `/review` 등, 또는 없음 |
| 모델 (백그라운드만) | `sonnet`(기본), `opus`, `haiku`, 전체 모델 이름 |
| 최대 반복 횟수 | 기본 10회 |
| 완료 조건 | 직접 말하는 체크리스트 |

확인하면 스크립트가 바로 시작돼요. 이번 설정은 다음에 다시 쓸 수 있게 프리셋으로 저장돼요.

## 동작 방식

긴 프롬프트 하나에 다 넣으면 웹 크롤링 같은 무거운 단계가 나머지를 밀어낼 수 있어요. Ralph-X는 단계마다 `claude -p`(프롬프트 하나에 답하고 끝나는 Claude Code 실행 방식) 프로세스를 따로 띄워서, 각 단계가 짧은 프롬프트와 빈 컨텍스트로 시작해요. 만들어지는 스크립트의 핵심은 이래요.

```bash
for i in $(seq 1 $MAX_ITER); do
  # checklist.md에 "- [ ]" 항목이 없으면 일찍 끝나요
  claude -p --model "$MODEL" "$(cat "$PROMPT_DIR/step1.txt")"
  claude -p --model "$MODEL" "$(cat "$PROMPT_DIR/step2.txt")"
  claude -p --model "$MODEL" "$(cat "$PROMPT_DIR/step3.txt")"
done
```

- **기억은 파일에 남겨요.** 단계마다 `log.md`를 먼저 읽고, 끝날 때 요약을 덧붙여요. 다음 프로세스는 이 파일로 앞에서 한 일을 알아요.
- **체크리스트가 끝을 정해요.** 마지막 단계가 끝난 항목을 체크해요. 매 회차를 시작하기 전에 남은 항목이 없으면 멈춰요.
- **프롬프트를 실행 폴더에 보관해요.** `/tmp`가 아니라서 오래 돌아도 시스템 정리로 사라지지 않아요.
- **가끔만 도는 단계도 돼요.** 예를 들어 3회마다 한 번만 실행하게 할 수 있어요.
- **실행 기록끼리 덮어쓰지 않아요.** 같은 이름의 폴더가 있으면 `-2`, `-3`을 붙여요. 프로젝트에서 다른 반복이 돌고 있으면 Claude가 알려 주고, 멈출지 함께 돌릴지 취소할지 묻게 돼 있어요.

이 플러그인은 프로그램이 아니라 Claude에게 주는 지시문이에요. 따르는 틀은 [`skills/ralph-x/SKILL.md`](skills/ralph-x/SKILL.md)에 있어요.

## 파일

모두 프로젝트의 `ralph-x-runs/`에 생기고, 이 폴더는 `.gitignore`에 추가돼요.

| 파일 | 용도 |
|---|---|
| `<run>/run.sh` | 만들어진 스크립트 (백그라운드 방식) |
| `<run>/prompts/` | 단계별 프롬프트 (백그라운드 방식) |
| `<run>/log.md` | 단계끼리 넘기는 기록 |
| `<run>/checklist.md` | 완료 조건 |
| `<run>/session-state.json` | 회차 기록 (현재 대화 방식) |
| `presets.json` | 저장한 설정 |

## 현재 대화에서 돌리기

새 프로세스를 띄우지 않고, 열려 있는 대화에서 Claude가 직접 반복해요. 회차와 체크리스트가 남았을 때 Claude가 응답을 끝내지 못하게 막는 일은 Stop 훅(응답을 끝낼 때 실행되는 스크립트)인 [`hooks/ralph-x-gate.sh`](hooks/ralph-x-gate.sh)가 맡아요.

**훅은 직접 등록하세요.** 함께 들어 있는 [`hooks/hooks.json`](hooks/hooks.json)이 [공식 문서의 플러그인 훅 형식](https://code.claude.com/docs/en/plugins/components)과 달라서, 플러그인만 설치하면 켜지지 않을 가능성이 커요. 훅에는 `jq`가 필요해요. 먼저 내려받으세요.

```bash
curl -fsSL https://raw.githubusercontent.com/kangraemin/ralph-x/main/hooks/ralph-x-gate.sh -o ~/.claude/ralph-x-gate.sh
```

그다음 `~/.claude/settings.json`에 아래 내용을 기존 훅과 함께 추가하세요.

```json
{
  "hooks": {
    "Stop": [
      { "hooks": [{ "type": "command", "command": "bash ~/.claude/ralph-x-gate.sh" }] }
    ]
  }
}
```

### 다른 Stop 훅이 있다면

커밋을 요구하는 훅처럼 다른 Stop 훅이 있으면 "계속 진행하세요" 메시지가 묻혀서 Claude가 반복을 멈출 수 있어요. 다른 훅의 앞부분, 입력을 `INPUT`에 읽은 다음에 아래 코드를 넣으세요.

```bash
# Ralph-X 반복이 진행 중이면 건너뛰어요
CWD=$(echo "$INPUT" | jq -r '.cwd // ""')
if [ -n "$CWD" ]; then
  for sf in "$CWD"/ralph-x-runs/*/session-state.json; do
    [ -f "$sf" ] || continue
    if [ "$(jq -r '.active // false' "$sf")" = "true" ]; then
      exit 0
    fi
  done
fi
```

## 한계

- **사용량이 쌓여요.** 한 번 돌리면 `claude -p`를 최대 회차 × 단계 수만큼 불러요. 단계별 턴 제한은 없어요.
- **권한은 직접 정해요.** 스크립트가 권한 옵션을 넘기지 않아서, 각 단계는 내 Claude Code 설정대로 돌아요.
- **오류가 나면 끝나요.** 한 단계가 오류로 끝나면 스크립트도 멈춰요.
- **훅은 연달아 막지 않아요.** 한 번 막힌 직후 Claude가 다시 끝내려 하면 보내줘요.
- **세션 ID는 추정이에요.** 현재 대화 방식은 가장 최근 세션 파일을 골라요. 세션을 여러 개 열어 두면 훅이 다른 세션을 가리킬 수 있어요.

## 라이선스

[MIT](LICENSE)
