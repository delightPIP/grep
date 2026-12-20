# 2026-12-20 · 코어 샘플 실패·두더지 휴지통·파일명·설정 상태·보관함 건수·고르기 실패·입력 보존

- 날짜: 2026-12-20
- 주제: 전체 리뷰 #333 P4·P5 코어 2차(화면 계약·bridge-gen 포함 7건)

## 무엇을 했나

- `TerminalViewState.Line.samplesFailed`를 추가해 샘플 저장 실패 시 `✗ 샘플을 넣지 못함` + `샘플` 칩으로 표시할 수 있게 했다(U4-B-04·U10-B-05, ARC-010). 웹·iOS 렌더러도 새 줄을 처리하도록 맞췄다.
- `SaveTally`에 `inTrashNumbers`와 `failedFileNames`를 추가하고, `MoleLogic`·`MoleCopy`·`MoleViewJSON`이 휴지통 번호 나열·`되살리기` 버튼(`.revive`)과 실패 파일명 괄호 표기를 내보내도록 바꿨다(U5-B-05·U5-C-01, DSK-002).
- `SettingsState.status`(`idle`·`loading`·`error`)를 추가해 계정·연결 불러오기 실패 상태를 화면이 알 수 있게 했다(U5-A-06·U16-A-13).
- `ArchiveState`에 `total`·`pickError`, `ArchiveViewAction`에 `thumbnailFailed`(1회 자동 다시 받기), `TerminalHandoffCommands`에 진행 중 고르기 중복 무시(`pickingNumbers`)를 추가했다(U5-B-09·U16-A-11·U16-A-14).
- `TerminalViewAction.submittedPreservingInput`을 추가해 버튼·칩 실행 시 사용자가 입력줄에 치던 글을 지우지 않게 했다(U16-A-12).
- `Scripts/bridge-gen.sh`로 웹·Android 생성물 4곳을 다시 생성했다.

## 사람 판단

- 위 7건의 동작 방향은 전체 리뷰 #333 결정에서 사용자가 확정했고, 정책 동기화 PR #463에서 먼저 반영했다.
- `SettingsTests.swift`, `SaveBatchTests.swift`, `TerminalRelayedDropTests.swift`의 기존 상태 단언은 새로 추가된 필드(`status`, `inTrashNumbers`, `failedFileNames`)에 맞춰 갱신했다.

## 검증

- WSL `swift test`: `Features/Desktop`(32건), `Features/Settings`(9건), `Features/Archive`(24건), `Core/Data` `SaveBatchTests`(6건), `Features/Terminal` `TerminalSamplesTests`·`TerminalRelayedDropTests`·`TerminalViewJSONTests` 통과.
- 웹 Vitest 440건 통과, Android Swift·Kotlin 테스트 컴파일 및 문서 검사 통과.
