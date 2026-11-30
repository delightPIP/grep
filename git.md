# Git 사용 방식

두 사람(PO, 개발자)이 GitHub 이슈와 PR로 일했다. 숫자는 2026-11-30 기준이다. `main`의 커밋은 194개이고, 머지된 PR은 183개다.

## 브랜치

- 작업마다 `origin/main`에서 새 브랜치를 딴다. 작업 전에 `git fetch origin main`을 하고, 푸시 전에 `origin/main` 위로 리베이스한다([AGENTS.md](AGENTS.md)).
- 이름은 `<종류>/<짧은-설명>`이다. 머지된 PR의 브랜치를 종류별로 세면 다음과 같다.

| 종류 | 개수 |
|---|---|
| `feat/` | 85 |
| `docs/` | 30 |
| `claude/` (클라우드 에이전트 세션이 만든 브랜치) | 28 |
| `fix/` | 27 |
| `chore/`, `ci/`, `test/`, `refactor/` | 12 |

- 여러 갈래를 동시에 진행할 때는 `git worktree`로 폴더를 나눴다. 갈래는 서버(W1), 화면(W2), 코어(M)였다. 갈래마다 맡는 파일을 정해 두어 충돌을 막았다.

## 커밋

- 형식: `종류: 요약`
  - 종류: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`, `ci`
  - 요약: 한국어로 50자 이내. 끝에 마침표를 붙이지 않고, 괄호 scope도 쓰지 않는다.
- 예: `perf: 웹 Wasm을 release와 wasm-opt로 빌드해 크기 줄이기 (#342)`
- AI가 함께 쓴 커밋에는 `Co-Authored-By` 줄을 단다.

## 이슈와 PR

- 이슈는 모듈 하나에 하나를 둔다. 공유 계약(API, 화면 계약)을 먼저 고정하는 이슈를 앞에 두고, 나머지는 그 위에 쌓는다.
- PR 하나는 이슈 하나를 닫는다. 본문에 무엇을 바꿨는지, 어떻게 검증했는지, AI 활용 기록 번호를 적는다.
- `main`에는 squash로 머지했다(머지 커밋은 1개). 커밋 제목 끝의 `(#번호)`가 PR 번호다.
- 이슈·PR은 사람이 내용을 확인한 뒤에 올린다. 머지도 사람이 정한다.

## CI

PR마다 GitHub Actions가 바뀐 경로에 맞는 잡만 돌린다([ci.yml](.github/workflows/ci.yml)).

| 잡 | 하는 일 |
|---|---|
| `docs` | 문서 링크·목록 표·번호 참조 검사(`Scripts/check-docs.sh`), 정책 합격 기준 검사 |
| `architecture` | 구조 규칙 검사(`Scripts/check-architecture.sh`): 800줄 초과, RIB 역할 파일, 플랫폼의 직접 HTTP 요청 |
| `core`, `server`, `web`, `ios`, `android`, `desktop`, `mac` | 플랫폼별 빌드와 테스트 |

문서만 바뀐 PR은 `docs` 잡만 돌고, 나머지 잡은 건너뛴다.
