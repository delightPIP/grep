# 2026-11-29 · Android 보관함·설정 탭을 core Archive·Settings RIB에 잇기

- 작성자: @carti1108
- 이슈·PR: #217
- 커밋: 없음(커밋 전)

> **요약** Android 보관함 탭이 자체 `GET /items` 경로(`ArchiveLoaderHandle`)로 최근 목록만 받던 것을 걷어 내고, 보관함·설정 탭이 core `Archive`·`Settings` RIB 상태(`viewJSON`, ADR-0018)를 받아 그리게 했다. 탭 화면은 뒤 작업(#222~#225)이 파일 하나씩 고치도록 구역 파일로 나눴고, 지금 화면과 같게 그린다.

## 사용 도구

Claude Code(Opus 5.5), WSL Ubuntu-24.04(Swift 6.4.2, Swift Android SDK, OpenJDK 21).

## 요청

#195 뒤로 다시 정리된 Android 이슈(#217~#227) 중 다른 네 이슈를 막고 있는 #217부터 하라고 했다.

## AI 산출물

- Swift: 새 타깃 `FeatureArchiveAndroid`·`FeatureSettingsAndroid`(뷰 계약 구현, 상태 인코더, 브리지 거르기 변환), `AndroidAppViewFactory`의 `makeArchiveView`·`makeSettingsView`, `GrepBridge/ArchiveScreenHandle.swift`·`SettingsScreenHandle.swift`, `ScreenRegistry.latest`·`RibController.latestScreen`, 테스트 `TabScreensTests.swift`
- Kotlin: `ArchiveStateDecoder.kt`·`SettingsStateDecoder.kt`, `LoggedInTabsModel.kt`(core 상태를 받고 `open`·`more`·`select`를 보냄, `run(명령)`), `LoggedInTabsScreen.kt`(`rememberSwiftLoggedInTabsModel`), UI 구역 파일 `ArchiveSectionsView.kt`·`ArchiveDetailPane.kt`·`SettingsConnectionsSection.kt`·`SettingsCommandsSection.kt`, demo의 가짜 보관함 RIB, 테스트 `TabStateDecoderTest.kt`·`LoggedInTabsModelTest.kt`
- 삭제: Swift `GrepAndroid/Archive/*`, `GrepBridge/ArchiveHandle.swift`, `ArchiveTests.swift`, Kotlin `ArchiveItemLoader.kt`, `ArchivePageDecoderTest.kt`

## 사람의 판단

- 옛 조회 경로의 테스트를 지우고 바꾸는 것을 승인했다. 행 글자·요청·만료 규칙은 core 테스트가 맡고, Android 테스트는 상태 해석과 RIB 동작 전달만 본다.

## 검증

- WSL `swift test --disable-sandbox`: 15/15 통과(새 4건)
- WSL `./gradlew -PswiftAbis=x86_64 test :app:assembleDebug :feature:loggedin:demo:assembleDebug`: 단위 테스트 55건 통과(보관함·설정 20건), APK 두 개 빌드 통과. core가 #195로 크게 바뀐 뒤라 Swift 교차 빌드가 처음부터 돌아 19분 걸렸다

## 검증하지 못한 것

1. 에뮬레이터에서 실제 서버로 보관함 열기·더 보기를 확인하지 않았다.
2. 보관함 행 글자 규칙이 core `ItemRowText`와 Kotlin `decodeArchiveRow` 두 곳에 있다(`shortcut:` 주석). 터미널 디코더도 같은 규칙을 따로 갖는다.

## AI의 오류와 정정

- 보관함·설정 화면은 core `LoggedInRouter`가 화면 트리에 올리지 않는다. 터미널처럼 트리의 `id`로 찾을 수 없어, 등록부에서 종류로 가장 늦게 만든 화면을 찾게 했다.
- `GrepAndroid/Archive` 파일을 지우자 `DemoTerminalInteractor.swift`가 간접으로 받던 `import Foundation`이 사라져 Swift 빌드가 깨졌다. 그 파일에 직접 넣었다.
