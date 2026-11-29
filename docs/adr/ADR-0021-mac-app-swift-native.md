### ADR-0021 맥 데스크톱 앱은 Swift 네이티브로 만들고, 빠른 창은 iOS SwiftUI 화면을 macOS로 함께 빌드해 쓴다
- 상태: 채택
- 날짜: 2026-11-29
- 영역: 공통

> **요약** 맥 앱은 Tauri로 배포 웹을 띄우지 않고 Swift(AppKit + SwiftUI)로 만든다. 두더지는 core `FeatureDesktop`의 `MoleLogic`을 직접 부르고, 빠른 창은 iOS 화면 모듈(`Feature*UI`·`Feature*Adapter`·`GrepPlatform`)에 macOS 대상을 더해 같은 `GrepAppRoot` 트리를 그린다. OS 일은 `mac/Platform` 어댑터가 맡는다. ADR-0019는 Windows에만 적용한다.

#### 배경

ADR-0019는 데스크톱 앱이 배포 웹을 창에 띄우고 네이티브는 OS 기능만 맡는다고 정했다. 그 전제는 Windows였다. 맥은 Swift core를 그대로 실행할 수 있고, iOS 앱이 이미 같은 core 위에 SwiftUI 화면을 갖고 있다(#317). ADR-0020으로 두더지 판단도 core에 들어가서, 맥에서는 웹이나 Wasm을 거치지 않고 판단을 바로 부를 수 있다.

#### 결정

1. 맥 앱은 `mac/` 폴더의 Swift 앱이다. 메뉴 막대 앱(`LSUIElement`)으로 띄우고 두더지 창은 `NSPanel`로 만든다.
2. 두더지 판단은 `FeatureDesktop`의 `MoleLogic`을 직접 부른다(ADR-0020 결정 3). 카드 문구와 시간을 맥에서 새로 쓰지 않는다.
3. 빠른 창은 iOS 화면 모듈을 macOS에서도 빌드해 쓴다. iOS 전용 API를 쓰는 곳은 `#if os(iOS)`로 나눈다.
4. OS 일(패널, 메뉴 막대, 전역 단축키, 켤 때 시작, 클릭 통과, 전체 화면 감지, 끌어다 놓기, 클립보드)은 `mac/Platform`이 맡는다. 값(여백·붙는 거리·창 크기·주기)은 Windows 어댑터(`desktop/src-tauri`)와 같게 둔다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| Windows처럼 Tauri로 배포 웹을 띄운다 | core가 Wasm으로 한 벌 더 돌고, 맥에서 이미 쓸 수 있는 Swift core와 iOS 화면을 두고 웹 화면을 쓴다 |
| Mac Catalyst로 iOS 앱을 그대로 올린다 | 항상 위 투명 패널, 메뉴 막대 앱, 클릭 통과처럼 AppKit 창을 직접 다뤄야 하는 일이 어렵다 |
| 맥 전용 화면을 새로 짠다 | iOS와 같은 화면을 두 벌 유지해야 한다 |

#### 결과

- 얻는 것: 맥은 판단과 화면을 iOS·core와 한 벌로 쓴다. 웹 로딩과 Wasm 없이 바로 뜬다.
- 비용: iOS 화면 모듈이 macOS에서도 빌드되도록 지켜야 한다(CI에서 맥 빌드로 확인). 데스크톱 OS 어댑터는 Rust와 Swift 두 벌이 된다.

#### 관련

ADR-0019(Windows 데스크톱 셸), ADR-0020(두더지 판단은 core), ADR-0015(iOS 앱), DSK-001~003, COM-003, #317
