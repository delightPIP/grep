# 2026-12-19 · 코어 확인 답 뒤 실패의 `→ 다시`와 묶음 넣기 뒤 선택

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U4-B-03, U4-A-05
- 커밋: 없음(커밋 전)

> **요약** 확인 질문에 답한 뒤 서버에 닿지 못하면 `→ 다시:`에 답 낱말(`버리기`·`비우기`·`지우기`·`끊기`)만 나오던 것을 처음 친 명령으로 고쳤다. 묶음 넣기 응답을 기다리는 동안 새로 고른 자료가 응답 때 선택에서 사라지던 것도 고쳤다.

## 사용 도구

Claude Code(Opus 5.5). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 남은 계획을 순서대로 진행하라고 했다(Mac 작업은 마지막). 첫 순서가 결정 없이 고칠 수 있는 코어 두 건이다.

## AI 산출물

- `TerminalCollectionCommands+Trash.swift`, `+Bundle.swift`, `TerminalBrowseCommands+Gather.swift`, `TerminalConnectionCommands.swift`: 확인 대기 값(`PendingBinEmpty`·`PendingBundleDelete`·`PendingSavedSearchDelete`·`PendingDisconnect`)에 처음 친 명령을 담고, 확인 뒤 실패·만료 때 그 명령을 `→ 다시`와 입력줄에 둔다. `PendingDrop.typed`는 있었는데 쓰지 않았다(U4-B-03, COM-010 규칙 1)
- `TerminalCollectionCommands+Bundle.swift`: 묶음 넣기가 성공하면 보낸 자료만 선택에서 뺀다. `버리기`와 같다(U4-A-05, ARC-003 규칙 4)
- 테스트 6개 추가, 테스트 대상에 `BundleDomain` 의존 추가

## 사람의 판단

- 사용자가 남은 계획을 순서대로 진행하라고 했다. #333 P3 이하 지적 PR은 묻지 않고 올려 CI 통과 시 머지하기로 앞서 정했다.

## 검증

새 테스트 6개가 구현 전에 실패하는 것을 확인했다. 이 PC의 WSL(Swift 6.4.2)에서 `Features/Terminal` 전체 통과. 기존 테스트의 단언은 바꾸지 않았다.

앱에서 눈으로 확인하지 않았다.

## AI의 오류와 정정

- 확인 뒤 세션이 만료되면 입력줄에 되살리는 글도 처음 친 명령으로 바뀐다. 전에는 답 낱말이 되살아났다.
- 지적에 함께 적힌 `넘기기` 성공 때 선택 전체를 비우는 것(`+Handoff.swift`)은 이번에 바꾸지 않았다. 클립보드 복사까지 기다리는 흐름이라 따로 본다.

## 근거 링크

- 정책: [COM-010](../../policies/common/COM-010-server-unreachable.md) 규칙 1·5, [ARC-003](../../policies/archive/ARC-003-bundles-as-folders.md) 규칙 4
