# 2026-12-04 · 이미 저장한 링크 확인을 core로 올리기(#336 1부)

- 작성자: Kiseok과 AI
- 이슈·PR: #336
- 커밋: 없음(커밋 전)

> **요약** 복사한 링크가 이미 저장된 것인지 확인하는 일(COM-003 규칙 5)을 core 두더지 세션(`MoleSession`)이 끝내게 했다. GrepData에 `ItemsAPI.lookupLink`, core Desktop에 `DesktopData`(`MoleLinkRepositoryImpl`)를 더했다. 웹 두더지 창의 `link-lookup.ts`를 지우고, 맥은 늘 `unknown`이던 확인을 core 경로로 바꿨다. 결정은 ADR-0027에 남겼다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows), Vitest

## 요청

- #364 뒤 다음 계획으로 #336을 진행한다. 순서는 1(링크 확인) → 3(공유 대기열 규칙) → 2(저장 결과 모으기)로 골랐다.

## AI 산출물

- core
  - GrepData `ItemsAPI.lookupLink`(`LinkLookupOutcome`: 있음·없음·세션 만료·실패·취소)
  - `DesktopDomain`: `MoleLinkRepository`, `MoleSession`(링크 확인을 직접 하고 바뀐 카드를 `onOutput`으로 냄)
  - 새 타깃 `DesktopData`: `MoleLinkRepositoryImpl`(앱 포트로 `GET /items/lookup`)
- 웹
  - `MoleBridge.swift`: 세션 사용, `@JS` `MoleOutputBridge`·`moleConnect`로 나중 결과를 보냄. `main.swift`가 앱 포트로 세션을 시작
  - `MoleBrainHost.deliver`, `app.ts`에서 `moleConnect` 연결
  - 지움: `link-lookup.ts`와 테스트, 두더지 화면의 `lookupLink` 처리, TS `lookUpLink` 할 일·`linkLookedUp` 소식
- 맥: `MoleController`가 세션을 쥐고 `links`를 받음, `MoleEffectHandler.lookUpLink`와 `MacAppDelegate`의 `.unknown` 구현 삭제, `Project.swift`에 `DesktopData`
- 문서: ADR-0027, COM-003 구현 줄·구현 차이·이력

## 사람의 판단

- #336을 1 → 3 → 2 순서로, 단계마다 PR 하나로 한다
- 아래 테스트 변경을 보고받고 승인했다
  - core: 새 `MoleSessionTests` 4개, `MoleLinkRepositoryTests` 5개(지운 웹 `link-lookup.test.ts`의 경우를 모두 옮김)
  - 웹: `link-lookup.test.ts` 삭제(대상 파일 삭제), 두더지 화면 테스트 `core가링크를확인하라하면_…` 삭제(화면이 더는 확인하지 않음), `MoleBrainHost.deliver` 테스트 추가
  - 맥: `MoleControllerTests`의 가짜 handler에서 `lookup`을 빼고 가짜 링크 저장소(`FakeLinkRepository`)로 옮김. 어설션은 그대로

## 검증

- core Desktop(Windows): `swift test` Domain 28개, Data 5개 통과
- 웹: `vitest run features/desktop-mole` 24개 통과
- `bash Scripts/check-docs.sh`, `bash Scripts/check-architecture.sh`, `bash Scripts/check-policy-acceptance.sh` 통과

## 검증하지 못한 것

1. 맥: Windows라 빌드·테스트하지 못했다. CI에서 확인한다
2. 웹 Wasm 빌드와 `tsc`: 이 PC의 BridgeJS 산출물이 오래되어 `moleConnect` 타입은 CI 빌드에서 확인한다
3. 실제 데스크톱 앱에서 이미 저장한 링크를 복사해 카드가 뜨지 않는지는 보지 못했다

## AI의 오류와 정정

1. 새 테스트를 먼저 썼지만, 구현 전에 실패하는지 돌려 보지 않고 구현까지 쓴 뒤 한 번에 돌렸다

## 발견 사항

1. `BrowseAPI.get`은 404를 `serverError`로 뭉쳐 `없음`과 `실패`를 가르지 못해, `lookupLink`는 상태 코드를 직접 본다
2. 두더지 통로(`moleHandle`)는 아직 앱 채널 밖의 손 BridgeJS 통로다

## 근거 링크

이슈 #336, ADR-0020, ADR-0027, COM-003 규칙 5, api/openapi.yaml `lookupLink`
