# 2026-12-25 · 리뷰 #333 결정 6건: 자세히 보기 칩 찍기, 보관함 새로고침, 공유 형식 8종·문구, 세션이 사라진 공유 보존

- 작성자: kiseok
- 이슈·PR: #411(전체 리뷰 #333의 U12-B-01, U12-B-03, U13-A-04, U13-B-03, U13-B-04, U17-A-05)
- 커밋: 없음(커밋 전)

> **요약** iOS·Android·웹에서 서로 다르게 동작하던 보관함과 공유를 정책 하나로 맞췄다. 보관함에서 연 자세히 보기의 칩은 iOS도 입력줄에 찍기만 하고, 공유는 COM-004의 8종을 받으며, 세션만 사라진 공유 대기 건은 Android도 남겨 둔다. 여섯 건 모두 사용자가 추천안으로 정했다. 교차 리뷰에서 앱이 켜진 채 만료되면 공유가 지워지는 문제(P1)와 P2 세 건이 나와 같은 브랜치에서 고쳤다.

## 사용 도구

Claude Code(Opus 5.6), docs:policy-manager·docs:adr-manager·docs:ai-usage·core-dev:commit-rules 스킬, 웹 문서를 읽는 서브에이전트 1개, Tuist·`xcodebuild`, Android Studio에 든 `kotlinc`.

## 요청

이슈 #411에서 정해진 모바일·웹 여섯 건을 구현하고 정책을 고쳐 로컬 커밋까지 한다. 맡은 폴더는 `ios/`, `android/`, `web/features/archive/`, `docs/policies/`의 mobile·common·archive, `docs/adr/`다. `/tmp`에 DerivedData를 따로 만들지 않고 Android SDK를 새로 설치하지 않는다. Kotlin 빌드는 PR의 `android` 잡에서 확인한다.

교차 리뷰(REQUEST_CHANGES, P1 1건·P2 3건·P3 9건) 뒤에는 P1과 P2 네 건을 고치라는 요청을 받았다. 이때 `core/` 인증 포트와 생성 브리지, 웹 로그인 셸까지 고치는 것을 승인받았다.

## AI 산출물

- 자세히 보기 칩(U12-B-01): iOS 보관함에서 연 자세히 보기의 칩은 터미널로 옮겨 입력줄에 찍기만 한다(`LoggedInTabsModel.stageFromItemDetail`). MOB-002 규칙 2와 ARC-011 규칙 10에 서로의 범위를 적었다
- 보관함 새로고침(U12-B-03): 웹과 Android도 보관함에 다시 들어올 때마다 첫 쪽을 새로 받는다. ARC-007 규칙 14(새 규칙), MOB-001 규칙 6
- 일부 읽지 못함(U13-A-04): iOS 공유 결과에 `! 일부 첨부를 읽지 못함` 줄을 더한다. 읽는 코드를 공유 확장에서 `ios/Platform`으로 옮겨 테스트를 붙였다
- 모두 이미 저장됨(U13-B-04): 제목을 `✓ 이미 저장됨 N건`으로 하고 저절로 닫는다(iOS·Android). MOB-003 규칙 5·8
- 공유 형식(U13-B-03): iOS 활성화 규칙과 Android 인텐트 필터가 COM-004의 8종만 받는다. ADR-0031을 쓰고 ADR-IOS-009·ADR-AND-001의 상태를 일부 대체됨으로 바꿨다. COM-004 규칙 9, MOB-003 규칙 10(새 규칙)
- 세션이 사라진 공유(U17-A-05): Android가 다른 계정으로 바뀐 것과 로그인이 없는 것을 나누고, 로그인이 없으면 파일과 함께 `ShareHeldStore`에 남겼다가 같은 계정이 로그인하면 다시 올린다. MOB-003 규칙 9(새 규칙), 열린 질문 한 건을 닫았다

교차 리뷰 뒤 고친 것:

- 만료와 로그아웃 나누기(P1): core `AuthService`에 `clearExpiredSession`을 더하고 `RootInteractor.didExpire`가 `signOut` 대신 부른다. 이 메서드는 세션만 지운다. 공유 대기열·보존함·받아 둔 파일·실패 알림은 사용자가 로그아웃할 때만 지운다(iOS `ShareAccountGuard`, Android `AndroidAuthPort`). 기본 구현을 두지 않아, 새 플랫폼이 빠뜨리면 컴파일되지 않는다. 브리지 코덱은 `Scripts/bridge-gen.sh`로 다시 만들었다
- iOS 실패 알림(P2-1): 공유한 계정을 함께 적고, 지금 로그인한 계정 것만 보인다. 계정을 적지 않던 예전 파일은 누구 것인지 몰라 보이지 않고 지운다
- Android 파일 위치(P2-2): 받아 둔 파일과 긴 글을 캐시에서 `filesDir/share`로 옮기고 백업에서 뺐다
- 자동 테스트(P2-3): `ShareHeldStore`의 판단을 저장소를 주입받는 `HeldShares`로, 작업자의 뒷정리를 `settleShareWork`로 떼어 보존·다시 넣기·버리기·비우기와 만료 흐름을 시험한다(`ShareSessionExpiryTest`)

## 사람의 판단

- 여섯 건 모두 대시보드에서 추천안으로 정했다
- 첨부 안내 문구 `일부 첨부를 읽지 못함`과 제목 `✓ 이미 저장됨 N건`도 사용자가 정한 그대로 썼다
- 교차 리뷰의 P1·P2 네 건을 머지 전에 고치기로 했다. 만료 전용 경로를 따로 두는 것과 파일을 `filesDir` 아래로 옮기는 것도 이때 정해 줬다. P3 아홉 건은 요청에 없어 고치지 않았다

## 검증

처음 커밋할 때:

- iOS `Grep-Workspace` 전체 351건, 웹 465건 통과. 새 iOS·웹 테스트는 구현 전에 실패하는 것을 먼저 봤다
- 맥도 함께 쓰는 `FeatureLoggedInAdapter`, `GrepPlatform`을 macOS로 빌드해 성공
- iOS 시뮬레이터에 앱을 설치하고 시스템의 확장 고르기 결과를 봤다. 8종·링크·글과 png·zip 묶음에는 그렙이 나오고, zip·gif·mov만 있으면 나오지 않았다

교차 리뷰 뒤:

- 고치기 전에 새 기대값이 실패하는 것을 먼저 봤다. core 1건, iOS 4건, 웹 2건, Android 5건(만료가 로그아웃으로 처리돼 보존한 공유가 지워지는 것 포함)
- iOS `Grep-Workspace` 전체 358건, 웹 `npm test` 35개 파일 467건 통과
- core 패키지 8개 `swift test` 516건, Android Swift 패키지 17건 통과. `bridge-gen.sh --check`로 생성물이 계약과 같은 것을 봤다
- `GrepPlatform`을 macOS로 다시 빌드해 성공
- Android: Android Studio에 든 컴파일러로 인증 포트·공유·백업 규칙·매니페스트 테스트 73건 통과. 인증 포트는 실제 코드로, WorkManager 실행과 Compose 화면은 대역으로 돌렸다. `LoggedInTabsModelTest` 28건은 처음 커밋할 때 통과했고 그 뒤 고치지 않았다
- `check-docs.sh`, `check-architecture.sh`, `check-policy-acceptance.sh` 통과

## 검증하지 못한 것

1. Android의 Gradle 빌드와 Compose·WorkManager가 든 코드는 PR의 `android` 잡에서 처음 돈다. `MainActivity`는 일부만 확인했다
2. iOS·Android의 실제 공유 시트를 손으로 눌러 저장해 보지 못했다. 8종 공유, zip만 공유, 일부를 읽지 못한 공유를 기기에서 확인해야 한다
3. 앱을 켜 둔 채 만료시키고 같은 계정으로 다시 로그인하는 흐름은 자동 테스트로만 봤다. 실제 계정과 기기로 돌리지 못했다
4. 웹 `npx tsc --noEmit`은 로컬에서 만들지 않은 wasm 산출물이 없어 오류 2건이 난다. 바꾼 파일의 오류는 없다

## AI의 오류와 정정

1. iOS 활성화 규칙을 처음에 `BETWEEN {1, 10}`으로 썼다. 일반 `NSPredicate`로는 맞았지만 iOS는 이 식을 안전하지 않다고 보고 늘 거짓으로 처리해, 어떤 공유에도 그렙이 보이지 않았다. 시뮬레이터에서 찾아 `>= 1`과 `<= 10` 두 견주기로 나눴고, ADR-0031에 적었다
2. 파일 이름을 `suggestedName`에서만 읽었더니 시뮬레이터에서 원래 이름 대신 형식 설명이 나왔다. 파일 주소에서 원래 이름을 읽게 고쳤다
3. 세션이 사라진 공유를 보존한다고 적고 구현했지만, 앱이 켜진 채 만료되면 core가 로그아웃과 같은 `signOut`을 불러 두 앱이 대기열과 보존한 공유를 모두 지웠다. 공유 쪽 코드만 보고 만료 경로를 따라가지 않아 놓쳤고, 교차 리뷰가 찾았다. "세션만 사라졌을 때는 부르지 않는다"고 쓴 주석과 정책의 구현 위치도 사실과 달랐다
4. 처음 만든 `ShareHeldStoreTest`는 값을 바꾸고 나누는 함수만 시험해 3번을 드러내지 못했다

## 발견 사항

1. 보관함 탭에 들어가는 웹 코드는 `web/features/logged-in/view.tsx`에 있어 맡은 폴더 밖이지만 고쳤다
2. 맥 빠른 창도 같은 모델을 써서 자세히 보기의 칩이 찍기만으로 바뀐다. `mac/`은 고치지 않는 폴더라 옛 이름의 전달 메서드(`runFromItemDetail`)를 남겼다
3. 저장됨과 이미 저장됨이 섞인 결과는 iOS에서는 저절로 닫히고 Android에서는 닫히지 않는다. 이번 결정에 없어 그대로 뒀다
4. `docs/planning/design-mobile-desktop.md`에 공유로 받는 종류가 옛 내용(링크·글·이미지·PDF)으로 남아 있다
5. `Scripts/`를 고치지 않아 `check-policy-acceptance.sh`에 새 규칙의 검사를 넣지 못했다
6. 교차 리뷰의 P3는 남아 있다. 사용자에게 영향이 있는 것은 iOS가 로그인 직후 대기열을 바로 비우지 않아 올리는 때가 늦어질 수 있는 것, Android 실패 알림 저장소가 백업에 실리는 것이다

## 근거 링크

이슈 #411, 원래 리뷰 #333, ADR-0031
