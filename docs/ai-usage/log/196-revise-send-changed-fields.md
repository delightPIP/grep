# 2026-12-17 · 고치기가 바뀐 칸만 보내게 하기

- 작성자: kiseok
- 이슈·PR: #397 (전체 리뷰 #333의 P2 지적 U4-B-02, U4-A-02b)
- 커밋: 없음(커밋 전)

> **요약** `고치기 N` 편집 칸에서 제목만 바꿔 저장해도 손대지 않은 요약 칸의 값(AI 한 줄 요약)이 같이 서버로 가서 `직접 고친 요약`으로 굳던 것을 고쳤다. core `submitRevise`가 편집 칸을 열 때 값(`viewState.revising`)과 달라진 칸만 보낸다. 아무 칸도 바뀌지 않았으면 요청을 보내지 않고 `· 취소됨`을 찍는다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

#333 리뷰 결과의 수정 계획 1단계. 이슈를 먼저 올린 뒤 결정이 필요 없는 P2부터 고치기.

## AI 산출물

- `core/Features/Terminal/TerminalCollections/Sources/TerminalCollectionCommands+Revise.swift`: `submitRevise`가 열 때 값과 달라진 칸만 `title`·`summary`로 넘긴다. 열린 편집 칸이 없거나 번호가 다르면 전처럼 비어 있지 않은 칸을 보낸다
- `core/Features/Terminal/TerminalMain/Tests/TerminalReviseTests.swift`: 제목만 바꾼 경우, 요약만 바꾼 경우, 아무 칸도 바꾸지 않은 경우 테스트 3개 추가. 기존 테스트의 단언은 바꾸지 않았다
- `docs/policies/archive/open-questions.md`: 아무 칸도 바꾸지 않고 저장할 때의 출력 줄을 열린 질문으로 추가

## 사람의 판단

- 이슈를 먼저 올리고 수정을 시작하라는 지시
- 수정 순서(결정이 필요 없는 P2 먼저)는 AI가 제안했고 사용자가 진행을 승인했다

## 검증

core `FeatureTerminal` 테스트(새 테스트 3개는 고치기 전에 실패하는 것을 먼저 확인), `check-architecture.sh`·`check-docs.sh` 통과. 플랫폼 코드는 바꾸지 않았다. 세 플랫폼의 편집 칸은 두 칸의 현재 값을 그대로 넘기고 core가 고른다.

## AI의 오류와 정정

- 아무 칸도 바꾸지 않고 저장할 때 무엇을 찍을지는 정책과 명령 문서에 없다. 빈 칸 제출이 `· 취소됨`인 기존 동작에 맞췄고, 열린 질문으로 남겼다.
- 리뷰는 `89bd59a` 기준이었고 그 뒤 main에 core 리팩터링 16건이 들어왔다. 이슈에 적은 줄 번호는 지금 코드와 다를 수 있어, 고치기 전에 현재 코드로 다시 확인했다.

## 근거 링크

없음(커밋 전)
