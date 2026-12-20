# 2026-12-20 · 코어 기기 시간대·찾아두기 실패·묶음 지표·범위 상한·가져오기 폴링·두더지 카드

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U1-B-04, U3-B-02, U4-B-08, U4-B-09, U4-C-02, U5-A-04, U5-B-04, U5-B-06, U7-C-01, U8-A-09
- 커밋: 없음(커밋 전)

> **요약** 사용자 결정(#463 정책 동기화)에 따라 코어(Swift) 10건의 지적을 반영했다. 시점 파서를 기기 시간대 기준으로 통일하고, `찾아두기` 더 보기 실패 줄을 `✗ 찾아두기 안 됨`으로, 묶음 넘기기 측정 이벤트 `bundle`을 추가했으며, 범위 200개 초과 이유 표시, 북마크 가져오기 폴링 연속 5회 실패 중단, 가져오기 대기 중 두더지 놓기 일반 저장, 두더지 복사 링크 카드(COM-003·`무시`·늦은 응답 무시), 받지 않는 형식 카드 안 닫힘, 20MB 초과 올림 표기를 구현했다.

## 사용 도구

Antigravity(Gemini).

## 요청

서버 PR(#464·#465) 머지 뒤, 코어 결정 사항 첫 묶음을 구현해 PR을 올렸다.

## AI 산출물

- `PeriodParser.swift` · `ArchiveQuery.swift`: `timeZone: TimeZone = .current` 기기 시간대 기준 및 동적 RFC 3339 오프셋(U1-B-04)
- `TerminalContext.swift` · `TerminalInteractor.swift` · `TerminalBrowseCommands+Gather.swift`: `TerminalListSource.gather` 추가로 `찾아두기` 더 보기 실패 시 `✗ 찾아두기 안 됨`(U3-B-02)
- `HandoffRepository.swift` · `EventsAPI.swift` · `HandoffRepositoryImpl.swift` · `TerminalHandoffCommands+Handoff.swift`: `bundle` 방식 이벤트 전송(U4-B-08)
- `TerminalCollectionCommands+Trash.swift`: 범위 200개 초과 시 `(한 번에 200개까지)` 이유 표시(U4-B-09)
- `TerminalSaveCommands+Import.swift`: 진행 조회 연속 5회 실패 시 폴링 중단 및 실패 줄 출력(U4-C-02)
- `TerminalSaveCommands.swift`: 두더지 릴레이(`relayID != nil`)는 가져오기 대기 중이어도 일반 자료 저장으로 처리(U7-C-01)
- `MoleValues.swift` · `MoleLogic.swift` · `MoleCopy.swift`: 늦은 복사 링크 응답 무시(U5-A-04), COM-003 문구·`무시` 버튼(U5-B-04), 받지 않는 형식 ✗ 줄·안 닫힘(U5-B-06), 20MB 초과 올림 표기(U8-A-09)
- 테스트: `MoleLogicTests`, `TerminalPeriodTests`, `ArchiveQueryTests`

## 사람의 판단

- #463 이전 사용자 결정대로 구현했다(`U5-B-04` 기존 단언 변경 포함).

## 검증

- WSL Swift 테스트(`Features/Desktop`, `Features/Terminal`, `Core`) 통과
- `bash Scripts/check-docs.sh`, `bash Scripts/check-policy-acceptance.sh` 통과

## AI의 오류와 정정

- 없음.

## 근거 링크

- 정책: [COM-003](../../policies/common/COM-003-desktop-clipboard-link-prompt.md), [COM-010](../../policies/common/COM-010-server-unreachable.md), [ARC-001](../../policies/archive/ARC-001-item-number.md), [ARC-007](../../policies/archive/ARC-007-archive-auto-groups.md), [ARC-008](../../policies/archive/ARC-008-trash-30-days.md), [DSK-002](../../policies/desktop/DSK-002-drop-to-save.md)
