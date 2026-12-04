# 2026-12-04 · 피처 뷰 계약을 라이브러리 StateViewContract로 옮기기

- 작성자: Kiseok과 AI
- 이슈·PR: 없음, #376(0.4.0) 다음
- 커밋: 없음(커밋 전)

> **요약** 보관함·로그인 전·설정·터미널의 뷰 계약을 `StateViewContract<상태, 액션>` 별칭으로 바꾸고(ADR-0028), 인터랙터가 `onAction`으로 입력을 받게 했다. Android·웹 화면 클래스 8개는 범용 `StateChannelViewControllable`의 별칭이 됐다. iOS·맥 어댑터, 테스트 가짜와 테스트의 입력 보내기도 `onAction`으로 바꿨다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows)

## 요청

- 0.4.0의 새 계약으로 옮기라고 했다

## AI 산출물

- core: 네 피처 Interface 계약을 별칭으로(`PresentableListener`·`Presentable`·`ViewControllable` 삭제), 인터랙터·라우터, 테스트 가짜(`Testing`)
- Android·웹: `<피처><플랫폼>Screen`을 범용 채널 화면 별칭으로, Android 데모 터미널 인터랙터
- iOS·맥: `LoggedOutScreen`, `TerminalScreen`, `LoggedInTabsComposer`(탭 뷰 두 개), 터미널 예제 앱
- 문서: ADR-0028, ADR-0025 상태 줄

## 사람의 판단

- 0.4.0의 새 계약으로 옮기라고 했고, 테스트 변경(입력 보내기와 뗀 뒤 확인의 `listener` → `onAction`, 어설션 4줄 포함)을 보고받고 승인했다

## 검증

- core(Windows): Archive·LoggedOut·Settings·Terminal(271개)·LoggedIn·Desktop·App 테스트 통과
- `android/swift` 빌드·테스트 16개 통과, 웹 피처 타깃 4개 빌드 성공
- `check-docs`, `check-architecture`, `bridge-gen --check` 통과
- 테스트 어설션의 뜻은 바꾸지 않았다. 입력 보내기 `listener?.handle(x)` → `onAction?(x)`, 뗀 뒤 확인 `listener == nil` → `onAction == nil`로만 바꿨다. iOS `LoggedInTabsComposerTests`는 스파이를 리스너 대신 클로저로 붙인다

## 검증하지 못한 것

1. iOS·맥(Tuist), 웹 Wasm 전체 빌드(`GrepWeb`), Android 앱은 CI에서 확인한다. 웹 전체 호스트 빌드는 JavaScriptKit 플러그인이 Windows에서 컴파일되지 않아(`stderr`) 돌리지 못했다

## AI의 오류와 정정

1. 라이브러리 ADR을 `ADR-0048`로 적어 문서 검사가 없는 번호로 잡았다. "라이브러리 ADR 48번"으로 고쳤다
2. 구현 클래스가 별칭(`class X: SettingsViewContract`)을 채택하게 했다. Windows Swift 6.4.2는 받지만 CI의 Xcode Swift는 "타입 인자가 붙은 프로토콜을 상속할 수 없다"로 iOS·맥 빌드가 실패했다. 구현 클래스 10개가 `StateViewContract`를 직접 채택하고, 상태·액션 타입은 `render`·`onAction`에서 추론되게 고쳤다. 별칭은 `any <피처>ViewContract` 자리에만 쓴다

## 발견 사항

1. 네 피처 모두 슬롯이 없어 `SlotViewContract`는 쓰지 않았다. LoggedIn은 뷰 계약 없이 자식을 탭으로 둔다
2. Android·웹 피처 모듈을 채널 팩토리 하나로 합치는 일은 하지 않았다. 두 패키지가 공유하려면 core에 채널 의존 모듈이 필요하다(ADR-0028 대안)

## 근거 링크

ADR-0028, ADR-0025, carti-RIBs-Swift ADR 48번, #376
