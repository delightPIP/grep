# 2026-12-25 · 리뷰 #333 결정 6건: 자세히 보기 칩 찍기, 보관함 새로고침, 공유 형식 8종·문구, 세션이 사라진 공유 보존

- 작성자: kiseok
- 이슈·PR: #411(전체 리뷰 #333의 U12-B-01, U12-B-03, U13-A-04, U13-B-03, U13-B-04, U17-A-05)
- 커밋: 없음(커밋 전)

> **요약** iOS·Android·웹에서 서로 다르게 동작하던 보관함과 공유를 정책 하나로 맞췄다. 보관함에서 연 자세히 보기의 칩은 iOS도 입력줄에 찍기만 하고, 공유는 COM-004의 8종을 받으며, 세션만 사라진 공유 대기 건은 Android도 남겨 둔다. 여섯 건 모두 사용자가 추천안으로 정했다.

## 사용 도구

Claude Code(Opus 5.6), docs:policy-manager·docs:adr-manager·docs:ai-usage·core-dev:commit-rules 스킬, 웹 문서를 읽는 서브에이전트 1개, Tuist·`xcodebuild`, Android Studio에 든 `kotlinc`.

## 요청

이슈 #411에서 정해진 모바일·웹 여섯 건을 구현하고 정책을 고쳐 로컬 커밋까지 한다. 맡은 폴더는 `ios/`, `android/`, `web/features/archive/`, `docs/policies/`의 mobile·common·archive, `docs/adr/`다. `/tmp`에 DerivedData를 따로 만들지 않고 Android SDK를 새로 설치하지 않는다. Kotlin 빌드는 PR의 `android` 잡에서 확인한다.

## AI 산출물

- 자세히 보기 칩(U12-B-01): iOS 보관함에서 연 자세히 보기의 칩은 터미널로 옮겨 입력줄에 찍기만 한다(`LoggedInTabsModel.stageFromItemDetail`). MOB-002 규칙 2와 ARC-011 규칙 10에 서로의 범위를 적었다
- 보관함 새로고침(U12-B-03): 웹과 Android도 보관함에 다시 들어올 때마다 첫 쪽을 새로 받는다. ARC-007 규칙 14(새 규칙), MOB-001 규칙 6
- 일부 읽지 못함(U13-A-04): iOS 공유 결과에 `! 일부 첨부를 읽지 못함` 줄을 더한다. 읽는 코드를 공유 확장에서 `ios/Platform`으로 옮겨 테스트를 붙였다
- 모두 이미 저장됨(U13-B-04): 제목을 `✓ 이미 저장됨 N건`으로 하고 저절로 닫는다(iOS·Android). MOB-003 규칙 5·8
- 공유 형식(U13-B-03): iOS 활성화 규칙과 Android 인텐트 필터가 COM-004의 8종만 받는다. ADR-0031을 쓰고 ADR-IOS-009·ADR-AND-001의 상태를 일부 대체됨으로 바꿨다. COM-004 규칙 9, MOB-003 규칙 10(새 규칙)
- 세션이 사라진 공유(U17-A-05): Android가 다른 계정으로 바뀐 것과 로그인이 없는 것을 나누고, 로그인이 없으면 파일과 함께 `ShareHeldStore`에 남겼다가 같은 계정이 로그인하면 다시 올린다. MOB-003 규칙 9(새 규칙), 열린 질문 한 건을 닫았다

## 사람의 판단

- 여섯 건 모두 대시보드에서 추천안으로 정했다
- 첨부 안내 문구 `일부 첨부를 읽지 못함`과 제목 `✓ 이미 저장됨 N건`도 사용자가 정한 그대로 썼다

## 검증

- iOS `Grep-Workspace` 전체 351건 통과. 새 테스트는 구현 전에 실패하는 것을 먼저 봤다
- 웹 `npm test` 35개 파일 465건 통과. 새 테스트 2건은 구현 전에 실패하는 것을 먼저 봤다
- Android: Android Studio의 컴파일러로 공유 관련 단위 테스트 43건과 `LoggedInTabsModelTest` 28건 통과. 브리지와 Compose 자리는 임시 대역을 썼다
- 맥도 함께 쓰는 `FeatureLoggedInAdapter`, `GrepPlatform`을 macOS로 빌드해 성공
- iOS 시뮬레이터에 앱을 설치하고 시스템의 확장 고르기 결과를 봤다. 8종·링크·글과 png·zip 묶음에는 그렙이 나오고, zip·gif·mov만 있으면 나오지 않았다
- `check-docs.sh`(이 파일을 넣기 전), `check-architecture.sh`, `check-policy-acceptance.sh` 통과. 이 파일의 목록 표 행은 머지할 때 넣기로 해 그 전에는 `check-docs.sh`가 알린다

## 검증하지 못한 것

1. Android의 Gradle 빌드와 Compose·WorkManager가 든 코드는 PR의 `android` 잡에서 처음 돈다. `MainActivity`는 일부만 확인했고, Android 새 테스트는 구현 전에 실패하는 것을 보지 못했다
2. iOS·Android의 실제 공유 시트를 손으로 눌러 저장해 보지 못했다. 8종 공유, zip만 공유, 일부를 읽지 못한 공유를 기기에서 확인해야 한다
3. 오프라인 공유 뒤 다른 기기에서 `로그아웃 모든기기`를 하고 다시 로그인하는 흐름은 실제 계정으로 돌리지 못했다
4. 웹 `npx tsc --noEmit`은 로컬에서 만들지 않은 wasm 산출물이 없어 오류 2건이 난다. 바꾼 파일의 오류는 없다

## AI의 오류와 정정

1. iOS 활성화 규칙을 처음에 `BETWEEN {1, 10}`으로 썼다. 일반 `NSPredicate`로는 맞았지만 iOS는 이 식을 안전하지 않다고 보고 늘 거짓으로 처리해, 어떤 공유에도 그렙이 보이지 않았다. 시뮬레이터에서 찾아 `>= 1`과 `<= 10` 두 견주기로 나눴고, ADR-0031에 적었다
2. 파일 이름을 `suggestedName`에서만 읽었더니 시뮬레이터에서 원래 이름 대신 형식 설명이 나왔다. 파일 주소에서 원래 이름을 읽게 고쳤다

## 발견 사항

1. 보관함 탭에 들어가는 웹 코드는 `web/features/logged-in/view.tsx`에 있어 맡은 폴더 밖이지만 고쳤다
2. 맥 빠른 창도 같은 모델을 써서 자세히 보기의 칩이 찍기만으로 바뀐다. `mac/`은 고치지 않는 폴더라 옛 이름의 전달 메서드(`runFromItemDetail`)를 남겼다
3. 저장됨과 이미 저장됨이 섞인 결과는 iOS에서는 저절로 닫히고 Android에서는 닫히지 않는다. 이번 결정에 없어 그대로 뒀다
4. `docs/planning/design-mobile-desktop.md`에 공유로 받는 종류가 옛 내용(링크·글·이미지·PDF)으로 남아 있다
5. `Scripts/`를 고치지 않아 `check-policy-acceptance.sh`에 새 규칙의 검사를 넣지 못했다

## 근거 링크

이슈 #411, 원래 리뷰 #333, ADR-0031
