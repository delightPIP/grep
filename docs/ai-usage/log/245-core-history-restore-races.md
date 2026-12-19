# 2026-12-19 · 코어 기록 되살리는 동안 끼어든 것과 뗀 뒤 고치기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U3-A-02, U3-A-03, U3-A-04, U4-A-X1, U3-C-01
- 커밋: 없음(커밋 전)

> **요약** 기록을 읽는 동안 연 고치기 창과 끝난 넘기기가 되살린 뒤 사라지던 것, 되살린 줄을 앞에 붙여 `더 보기`가 엉뚱한 줄에 이어 붙던 것, 화면을 뗀 뒤에도 공유 실패 알림을 꺼내 잃던 것을 고쳤다. 화면을 떼서 취소된 가져오기 읽기·담기 결과가 화면을 고치려다 멈출 수 있던 두 곳에 취소 확인을 넣었다.

## 사용 도구

Claude Code(Opus 5.5). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 남은 계획을 순서대로 진행하라고 했다. 세 번째 단계인 코어 기록 되살리기 경합이다.

## AI 산출물

- `TerminalInteractor+History.swift`: `restore`가 새 상태를 만들지 않고 지금 상태에 줄·입력·선택만 채운다. 고치기 창·끝난 넘기기·처리 중 수·열린 자세히 보기가 남는다(U3-A-02). 앞에 붙인 줄 수만큼 `더 보기` 자리를 민다(U3-A-03)
- `TerminalInteractor.swift`: `shiftListPage(by:)`. 받던 다음 쪽은 옛 자리라 버리고, 다시 누르면 새 자리로 받는다. `showShareFailures`가 꺼내기 전에 취소를 확인한다(U3-A-04, MOB-003 규칙 6 꺼낸 알림은 다시 나오지 않음)
- `TerminalSaveCommands+Import.swift`: 읽기 실패 catch에 취소 확인(U4-A-X1). `TerminalSaveCommands.swift`: 담기 결과 switch 앞에 취소 확인(U3-C-01)
- `CoreFakes.swift`: `FakeHistoryStore.holdsLoad`·`releaseLoad()`(읽기를 멈췄다 놓기), `FakeShareFailureInbox.remaining`
- 테스트 3개(`TerminalHistoryTests`)

## 사람의 판단

- 사용자가 남은 계획을 순서대로 진행하라고 했다. #333 P3 이하 지적 PR은 묻지 않고 올려 CI 통과 시 머지하기로 앞서 정했다.

## 검증

새 테스트 3개가 고치기 전에 실패하고 고친 뒤 통과했다. WSL Swift 6.4.2로 `Features/Terminal` 전체 301개 통과. `check-architecture.sh` 통과.

## AI의 오류와 정정

- 처음 만든 가짜 기록 저장소는 놓을 때의 기록을 돌려줘, 기다리는 동안 저장한 기록을 되살렸다. 실제 저장소처럼 부른 때의 기록을 읽게 고쳤다.
- 취소 확인 두 곳(U4-A-X1, U3-C-01)은 테스트가 없다. 가짜 파일 읽기를 멈출 수 없고, 뗀 뒤 고치면 `preconditionFailure`로 테스트 프로세스가 죽는다.
- 가져오기 진행 줄 자리(`progressIndex`)도 되살린 줄을 앞에 붙이면 어긋날 수 있다. 지적에 없고 기록을 읽는 수 ms 안에 가져오기를 시작해야 해 이번에는 두었다.

## 근거 링크

- 정책: [COM-009](../../policies/common/COM-009-terminal-history-kept.md), [MOB-003](../../policies/mobile/MOB-003-share-sheet-save.md)
