[English](./README.md) · **한국어**

# 🧠 second-brain

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/LICENSE-MIT-97CA00?style=for-the-badge&labelColor=3C3C3C" alt="License: MIT"></a>&nbsp;
  <a href="https://claude.com/claude-code"><img src="https://img.shields.io/badge/PLUGIN-CLAUDE_CODE-D97757?style=for-the-badge&labelColor=3C3C3C" alt="Claude Code plugin"></a>
</p>

**Claude Code를 위한 정직한 세션 인계 + 프로젝트 메모리.**

Claude Code는 세션이 끝나면 모든 걸 잊어버립니다. 기존 메모리 도구들은 모델이 *기억하는* 내용을 압축할 뿐이라 틀릴 수 있습니다. second-brain은 git에 근거해 *실제로 일어난 일*을 기록합니다.

**이 도구가 스스로에게 강제하는 규칙 — 스킬이 런타임에 그대로 따르는 문장입니다:**

> ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.

## 사이클

| 명령어 | 시점 | 하는 일 |
|---|---|---|
| `/second-brain:setup` | 최초 1회 | 레포 폴더에 `Projects/` 뼈대 생성, 볼트 등록, 첫 동기화 |
| `/second-brain:start-session` | 세션 시작 시 | 볼트 브리핑 + 지난 스레드 + 기계적 최신성 점검 (읽기 전용) |
| `/second-brain:end-session` | 세션 종료 시 / `/clear` 전 | 체크포인트: 무슨 일이 있었는지(커밋·파일·테스트 인용) + 다음 할 일(의도로 표기) |
| `/second-brain:analyze <repo>` | 가끔 | 근거 검증: 레포 노트를 새로 만들거나 어긋난 노트를 검증 — 마일스톤 체크가 일어나는 유일한 곳 |

## 설치

```
/plugin marketplace add Imtylerrrrrr/second-brain
/plugin install second-brain@second-brain
```

그다음, git 레포들이 들어있는 폴더에서 `/second-brain:setup` 을 실행하세요.

## 정직함을 지키는 방법

- **두 개의 레이어.** 순수 bash로 만든 Stop 훅이 매 세션 종료 후(최선 노력 방식 — `end-session`이 항상 명시적으로 동기화) 날것의 git 사실을 기록합니다(`_AUTO_status.md`) — LLM을 거치지 않으니 낡을 일이 없습니다. 서사 레이어(스레드, 마일스톤)는 엄격한 규칙 아래 명시적 커맨드로만 작성됩니다.
- **git에 고정된 인계.** `end-session`은 실제로 존재하는 커밋·파일·테스트만 기록할 수 있고, 그 시점의 HEAD 해시를 찍어둡니다. `start-session`은 이 앵커와 현재 HEAD를 비교하므로, 낡았는지 여부는 감이 아니라 측정값입니다.
- **근거 없이는 마일스톤도 없다.** 체크박스는 오직 `analyze`만, 그것도 인라인 인용이 있어야 채울 수 있습니다. README에 적혀 있다고 근거가 되는 건 아니고, 코드가 기준입니다. "45% 완료" 같은 건 절대 없습니다.

## 어디에 무엇이 쓰이는가

- `<vault>/Projects/` — `Dashboard.md`(인덱스) · `<repo>.md`(스레드 + 마일스톤) · `_PROTOCOL.md`(규칙) · `_AUTO_status.md`(기계 전용 git 사실)
- `<vault>/CLAUDE.md` — Claude가 규칙을 알 수 있도록 구분된 블록(`<!-- second-brain:start/end -->`)을 추가합니다. 몇 번을 다시 실행해도 안전하고 기존 내용을 덮어쓰지 않습니다.
- `~/.claude/second-brain/vaults` — 등록된 볼트 경로(일반 텍스트) · `sync.log`

## ⚠️ 보안 공개

이 플러그인은 **매 Claude Code 세션 종료 후 셸 스크립트를 실행하는 Stop 훅**을 포함합니다(`scripts/sync.sh`). 약 150줄짜리 순수 bash 스크립트로, 등록된 볼트 폴더를 읽고, 읽기 전용 `git` 쿼리를 실행하고, `Projects/`에 마크다운을 씁니다. 네트워크 호출은 없습니다(단, `--prs`를 직접 넘기면 `gh`를 사용합니다). **설치 전에 직접 읽어보세요** — 믿지 말고 확인하라는 게 이 도구의 취지니까요.

## 참고

- **Obsidian은 선택사항입니다.** 모든 파일은 표준 링크를 쓰는 일반 마크다운입니다. Obsidian 사용자는 위키링크로 자유롭게 바꿔도 됩니다 — sync는 frontmatter만 읽습니다.
- **Windows:** WSL이나 git-bash가 필요합니다(sync 스크립트가 bash라서요).
- **`end-session`을 건너뛰었다면?** git 사실은 최선 노력 방식의 훅을 통해 어차피 기록됩니다. 다음 `start-session`에서 앵커 비교로 그 공백이 드러납니다.

## 라이선스

MIT — [LICENSE](./LICENSE) 참고.
