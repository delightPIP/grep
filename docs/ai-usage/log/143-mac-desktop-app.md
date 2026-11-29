# 2026-11-29 · 맥 데스크톱 앱을 Swift 네이티브로 만들기

- 작성자: @carti1108
- 이슈·PR: #317
- 커밋: 04f8fd2..ad1b0a1 (12개)

> **요약** 맥 메뉴 막대 앱을 Swift로 만들었다. 두더지 창은 core `MoleLogic`을 직접 부르고, 빠른 창은 iOS 화면 모듈을 macOS로 함께 빌드해 쓴다(ADR-0021). PO 질문 3개는 미루고 구현부터 하기로 한 것, 폭별 배치(COM-011)를 맥에도 바로 넣기로 한 것은 사람이 정했다.

## 사용 도구

Claude Code(Opus 5.5), superpowers:writing-plans·executing-plans, docs:adr-manager, Tuist, xcodebuild, 리뷰 서브에이전트(Opus) 1회.

## 요청

맥 이슈를 확인하게 한 뒤, PO 질문은 놔두고 구현 계획을 세우라고 했다. 계획을 본 뒤 한 세션에서 직접 구현(Native)하라고 했다. 리뷰를 반영한 뒤 앱을 열어 보게 했고, 써 보면서 로그인 뒤 앱이 사라지는 문제와 넓힌 화면이 웹(Windows)과 다른 점을 알렸다.

## AI 산출물

- 구현 계획 `docs/superpowers/plans/2026-11-29-mac-desktop-app.md`(8개 Task)
- ADR-0021. ADR-0019는 맥에 한해 일부 대체됨으로 표시했다
- `mac/` Tuist 프로젝트
  - `GrepMacPlatform`: 자리 계산, 설정 저장, 놓기 저장(`ItemsAPI`), 링크 판단, 전역 단축키(Carbon), 켤 때 시작(`SMAppService`), 메뉴 막대, 복사한 링크 감시
  - `FeatureMacMole`: 두더지 패널, 카드, 끌어 옮기기, 놓기 받기
  - `GrepMac` 앱
- iOS 화면·어댑터·플랫폼 모듈에 macOS 대상 추가. iOS 전용 API는 `#if os(iOS)`로 나눔. `TerminalBurrowView` 공개, `LoggedInTabsModel.onStatus` 추가
- 폭별 배치 `LoggedInLayout`: 레일, 사이드바, 오른쪽 자세히 보기 칸. iPad에도 적용된다
- CI `mac` 잡, `mac-dmg.yml` 워크플로, `mac/README.md`
- 맥·iOS 테스트 추가: 자리 계산 13, 설정 4, 놓기 저장 6, 링크 판단 2, 클립보드 감시 5, 단축키 3, 켤 때 시작 2, 두더지 컨트롤러 7, 폭 경계 4, `onStatus` 2

## 사람의 판단

- #317의 PO 질문 3개(단축키, 클립보드 확인 주기, 서명)는 놔두고 구현부터 하기로 했다. 코드에는 임시값을 상수로 모으고 `#317 PO 확인 전`을 적었다.
- 계획을 받아들이고, 실행 방식으로 서브에이전트 대신 직접 구현을 골랐다.
- 리뷰 반영 뒤 앱을 직접 써 보고, Safari 로그인 뒤 앱이 사라진다고 알렸다.
- 넓힌 빠른 창에 사이드바와 오른쪽 자세히 보기가 없는 것이 의도인지 물었고, 계획에서 미뤘던 폭별 배치를 지금 넣으라고 했다.
- 고친 앱을 써 본 뒤 "다 된 것 같다"고 했다.

## 검증

- 맥 `tuist test GrepMacPlatform`, `FeatureMacMole` 통과. 맥 앱 Debug·Release 빌드 성공
- iOS `tuist test --no-selective-testing`(iPhone 17 Pro 시뮬레이터) 통과, iOS 앱 빌드 성공
- 로컬에서 Release 앱으로 `.dmg`(ad-hoc 서명)를 만들고, 그 앱이 두더지 창을 띄우는지 창 목록으로 확인했다
- 문서 검사, 구조 검사 통과
- 브랜치 전체를 리뷰 서브에이전트(Opus)가 리뷰했다. Important 8건 중 6건을 고쳤다. 화면 고르기와 숨김 카드는 먼저 실패하는 테스트를 쓰고 고쳤다
- 사람이 앱을 실행해 로그인과 넓힌 화면을 써 봤다

## 검증하지 못한 것

1. AI는 마우스 조작과 화면 기록 권한이 없어, 두더지 카드, 클릭 통과, 끌어 옮기기, Finder에서 놓기, 메뉴 막대, 단축키를 직접 확인하지 못했다. 창 크기와 자리만 창 목록으로 확인했다.
2. `mac-dmg.yml`과 CI `mac` 잡은 아직 GitHub에서 돌려 보지 않았다. `.dmg` 워크플로는 저장소 secret `SUPABASE_URL`·`SUPABASE_PUBLISHABLE_KEY`가 있어야 돈다.
3. 맥 클립보드 쓰기, 로그인 시트 기준 창, 끌어 옮기기, 로그인 완료 콜백 수정은 시스템 동작이라 단위 테스트가 없다.
4. 맥 카드 문구가 Windows 기준(`Ctrl Shift G`, `트레이`)이고, `⌘⇧G`가 다른 앱의 같은 단축키를 가로챈다. 둘 다 PO 결정이 필요해 고치지 않았다.
5. 맥에서는 이미 저장한 링크를 찾을 core API가 없어 복사한 링크를 늘 묻는다.

## AI의 오류와 정정

1. 빠른 창과 두더지 창이 `NSHostingView` 크기에 맞춰 줄거나 늘었다(92×70, 352×110). 창 목록으로 보고 `sizingOptions = []`로 고정했다.
2. 두더지 컨트롤러는 실패하는 테스트를 돌려 보기 전에 구현을 먼저 썼다(TDD 순서를 어김). 진행 기록에 남겼다.
3. 작업 중 다른 세션이 같은 폴더를 `test/ios-test-names` 브랜치로 바꿔, 커밋이 그 브랜치에 쌓였다. 리뷰어가 알려 줘서 알았다. 그 브랜치는 건드리지 않고 별도 worktree에서 `feat/mac-desktop-app`로 옮겼다.
4. `.dmg`를 로컬에서만 확인하고 됐다고 판단했다. 로컬에는 비밀 설정 파일이 있어서, CI에서 만든 앱은 로그인할 수 없다는 점을 놓쳤다. 리뷰어가 짚어서 secret을 넣는 단계를 더했다.
5. 맥에서 로그인을 마치면 앱이 멈췄다. 사람이 알려 줬고, 크래시 리포트에서 원인을 찾았다. `ASWebAuthenticationSession` 완료 콜백이 XPC 큐에서 불리는데, 클로저가 메인 actor로 추론돼 Swift 6 격리 검사에 걸렸다. 클로저를 `@Sendable`로 바꿨다.
6. 넓힌 빠른 창의 배치를 계획에서 별도 이슈로 미뤘는데, 완료 보고에 그 사실을 적지 않았다. 사람이 물어서 알렸고 바로 구현했다.
7. 리뷰에서 나온 그 밖의 문제: 맥 복사가 늘 거부됨, Dock 쪽으로 옮기면 주 화면으로 튐, 숨김 카드가 클릭을 막음, SwiftUI로 만든 끌어 옮기기가 불안정함. 모두 고쳤다.

## 근거 링크

#317, 커밋 04f8fd2..ad1b0a1(`feat/mac-desktop-app`, 아직 푸시하지 않음)
