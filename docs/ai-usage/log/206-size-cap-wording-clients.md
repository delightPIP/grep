# 2026-12-17 · 글 2MB·북마크 파일 8MB를 넘었을 때의 문구(클라이언트)

- 작성자: kiseok
- 이슈·PR: #404 (전체 리뷰 #333의 지적 U1-A-03)
- 커밋: 없음(커밋 전)

> **요약** 서버가 글 2MB·북마크 파일 8MB를 넘은 요청을 413으로 거절해도 화면에는 `서버 오류`로 보였다. core가 두 오류 코드를 읽어 실패 이유와 터미널 줄로 넘기고, 웹·iOS·Android가 정한 문구(`✗ 저장 안 됨: 2MB 넘음 (글 · <크기>)`, `✗ 가져오기 안 됨: 8MB 넘음 (<크기>)  → 나눠서 다시: 가져오기`)로 그린다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

앞 PR(#421)에서 미뤄 둔 클라이언트 문구. 문구와 값은 사용자가 앞에서 승인했다.

## AI 산출물

- core: `SaveFailure.textTooLarge(bytes:limitMegabytes:)`, 터미널 줄 `importTooLarge(bytes:limitMegabytes:)`, `ImportOutcome.tooLarge(bytes:)`, 상한 숫자를 둔 `ContentLimits`(새 파일). `ItemsAPI`·`ImportAPI`가 413의 `text_too_large`·`import_too_large`를 읽는다. 화면 계약 JSON, 두더지 문구, 공유 대기열의 다시 보내기 판정(다시 보내지 않음)
- 생성물: `Scripts/bridge-gen.sh`로 웹·Android 코덱과 타입 다시 만듦
- 웹: `lines/save.tsx`, `lines/import.tsx`, `output-line.tsx`
- iOS: `TerminalStateMapper+Keep.swift`, `TerminalStateMapper+Import.swift`, `TerminalStateMapper.swift`
- Android: 터미널 디코더 두 곳, 공유 시트 문구, 공유 실패를 core에 넘기는 JSON, `ShareSaver.swift`
- 테스트: core 파일 5개(`TerminalTests`, `TerminalImportTests`, `TerminalViewJSONTests`, `ShareQueueRulesTests`, `MoleLogicTests`), 웹 2개, iOS 2개, Android 4개
- 정책 COM-005 사용자 문구 두 줄·검증 방법·이력, `common/CHANGELOG.md`, `common/open-questions.md`에서 해당 줄 지움

## 사람의 판단

- 문구 두 개와 "나눠서 다시" 안내 승인(#421 때)

## 검증

core 새 테스트를 먼저 쓰고 구현했다. core `Terminal`(276개)·`Desktop`·`Core` 패키지 테스트, 웹 `vitest` 395개, Android `./gradlew test`와 `:app:assembleDebug`, `bridge-gen.sh --check`, `check-docs.sh`, `check-policy-acceptance.sh`, `check-architecture.sh` 통과. iOS는 로컬에서 빌드하지 못해 CI로 확인한다. 기존 테스트 단언은 바꾸지 않았다(`ShareQueueRulesTests`의 인자 목록과 `TerminalViewJSONTests`의 줄 목록에 항목을 더했다). 실제 서버에 2MB 넘는 글이나 8MB 넘는 북마크 파일을 보내 화면을 보는 확인은 하지 않았다.

## AI의 오류와 정정

- 상한 숫자(2, 8)는 서버 응답에 없어 core 상수로 두었다. 서버 값을 바꾸면 core `ContentLimits`와 Android 공유 쪽 상수 두 곳(`ShareSheet.kt`, `ShareFailureStore.kt`)도 같이 바꿔야 한다. Android 공유는 core 화면 상태를 거치지 않아 숫자를 따로 가진다.
- iOS 공유 시트는 거절 이유를 나누지 않고 `저장 안 됨: 받지 않는 형식이거나 너무 큼` 한 문구로 보인다. 이 PR에서 바꾸지 않았다.
- 웹 `tsc --noEmit`은 이 변경 전부터 `app.ts`·`support/app-channel.ts`에서 오류 4줄을 낸다(로컬에 wasm 내보내기 타입이 없음). 이 변경으로 늘지 않았다.

## 근거 링크

없음(커밋 전)
