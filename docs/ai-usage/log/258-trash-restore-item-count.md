# 2026-12-21 · 설정 휴지통에서 되살린 뒤 터미널 자료 건수 다시 받기

- 날짜: 2026-12-21
- 주제: 전체 리뷰 #333 iOS 지적 U12-B-06(#407)

## 무엇을 했나

- core 설정 화면 계약에 `SettingsViewAction.itemsRestored`를 더했다. 설정 Interactor는 부모에 `settingsDidRestoreItems()`로 알리고, 설정을 연 적이 있으면 계정(`자료 N`)을 다시 받는다.
- LoggedIn 컨테이너는 이 알림을 받으면 `GET /me`로 자료 건수를 다시 받아 터미널 `자료 N`에 그린다. 만료면 다른 탭과 같은 만료 처리로 간다.
- iOS 설정 › 휴지통(`TrashScreenModel`)이 되살린 뒤 `onRestored`로 이 동작을 보낸다.
- `Scripts/bridge-gen.sh`로 웹·Android 코덱과 TS·Kotlin 타입을 다시 만들었다(새 갈래 하나, 쓰는 곳은 iOS뿐).

## 사람 판단

- 사용자가 세 가지 길(core에 건수 갱신 추가, 터미널 `되살리기` 명령으로 보내기, 그대로 두기) 가운데 core에 건수 갱신을 더하는 길을 골랐다(2026-12-21).

## 검증

- core `Features/Settings` 10건, `Features/LoggedIn` 25건 `swift test` 통과(새 테스트 2건), `core/App` 빌드 통과.
- iOS `FeatureLoggedInAdapterTests` 65건 통과, `Grep` 스킴 빌드 통과. `android/swift` `swift build` 통과, `bridge-gen.sh --check` 통과.
