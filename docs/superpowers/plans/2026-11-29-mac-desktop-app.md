# 맥 데스크톱 앱(Swift 네이티브) 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 맥에서 두더지 창(항상 위 투명 패널)과 빠른 창(iOS SwiftUI 화면 재사용)을 띄우는 메뉴 막대 앱을 만들고, `.dmg`로 빌드한다.

**Architecture:** 두더지 판단은 core `FeatureDesktop`의 `MoleLogic`을 Swift에서 직접 부른다(ADR-0020 결정 3). 빠른 창은 iOS와 같은 `GrepAppRoot` 트리를 iOS 화면 모듈(`Feature*UI`·`Feature*Adapter`·`GrepPlatform`)로 그린다. 이 모듈들에 macOS 대상을 더한다. OS 일(패널, 메뉴 막대, 단축키, 켤 때 시작, 클릭 통과, 전체 화면 감지, 끌어다 놓기, 클립보드)은 `mac/Platform`의 어댑터가 맡는다.

**Tech Stack:** Swift 6, SwiftUI + AppKit(NSPanel·NSStatusItem), Carbon `RegisterEventHotKey`, ServiceManagement `SMAppService`, Tuist, GitHub Actions `macos-15`.

**Spec:** GitHub 이슈 #317, [ADR-0020](../../adr/ADR-0020-desktop-mole-logic-in-core.md), 정책 DSK-001~003·COM-003·COM-004·COM-011, Windows 어댑터 `desktop/src-tauri/src/*.rs`(동작 기준)

## Global Constraints

- macOS 14 이상(`core/Features/Desktop/Package.swift`의 `.macOS(.v14)`). Swift 언어 모드 6.
- 서버 주소 `https://grep-l7kv.onrender.com`(ios/Project.swift `apiBaseURL`과 같게). 번들 접두사 `com.unwrap.grep`, 맥 앱 번들 `com.unwrap.grep.mac`.
- 두더지 창 크기 350×110pt(두더지 130 + 카드 220), 가장자리 여백 24, 붙는 거리 48, 자리 저장 대기 400ms(card.rs·placement.rs와 같은 값).
- 메뉴 막대 항목 문구와 순서: `빠른 창 열기`, `1시간 숨기기`, `다시 보이기`, `컴퓨터 켤 때 시작`(체크), `복사한 링크 알림`(체크), `종료`.
- 숨기기 60분, 숨김 카드 3초, 빠른 창은 두더지 위 8pt(lib.rs `QUICK_GAP`).
- 전체 화면 감지 주기 2초(fullscreen.rs). 클릭 통과 판정 주기 50ms(card.rs `HIT_POLL`).
- 카드 문구·시간은 `MoleLogic`이 정한다. 맥 쪽에 문구를 새로 쓰지 않는다. 단, 메뉴 막대 항목과 로그 문구는 예외다.
- **PO 답 전 임시값(#317 질문 1~3).** 코드에 상수 하나로 모으고 `// #317 PO 확인 전` 주석을 단다.
  - 단축키 `Cmd+Shift+G`(DSK-003 Windows 값 그대로)
  - 복사한 링크 알림: `NSPasteboard.changeCount` 주기 읽기(1초). 설정 기본값은 꺼짐(settings.rs와 같음)
  - 서명 없이 ad-hoc 서명(`codesign -s -`)으로 `.dmg`를 만든다
- 테스트 이름 형식 `~했을때_~하면_~하는지`, given/when/then 주석([docs/dev-team-config.md](../../dev-team-config.md)).
- 코드 배치를 바꾸면 `bash Scripts/check-architecture.sh`, 문서를 바꾸면 `bash Scripts/check-docs.sh`를 돌린다.

## Review Focus

1. **두더지 자리를 저장한 모니터가 빠졌을 때**: 저장한 자리가 어느 화면 작업 영역에도 없으면 주 화면 오른쪽 아래에 둔다. Task 1의 `저장한자리가어느화면에도없을때_복원하면_주화면오른쪽아래인지`가 확인한다.
2. **카드가 바뀐 뒤에 옛 카드의 타이머가 끝날 때**: `cardExpired(id:)`는 옛 id로 가므로 새 카드를 닫지 않아야 한다. Task 4의 `카드가바뀐뒤_옛타이머가끝나면_새카드는남는지`가 확인한다.
3. **로그인 전에 끌어다 놓을 때**: 토큰이 없으면 저장하지 않고 `dropUnavailable`을 보내 `로그인` 카드를 띄운다. Task 5의 `로그인전일때_놓으면_dropUnavailable인지`가 확인한다.
4. **파일·링크·글을 섞어 여러 개 놓을 때**: 하나라도 실패하면 나머지는 저장하고 결과를 한 번에 합친다(`MoleDropResult`). Task 5의 `섞어놓았을때_하나가실패하면_나머지는저장되고합쳐지는지`가 확인한다.
5. **단축키가 이미 다른 앱에 잡혀 있을 때**: 등록이 실패하면 `shortcutFailed` 카드를 띄우고 앱은 계속 돈다. Task 6의 `단축키등록이실패하면_shortcutFailed를보내는지`가 확인한다.

---

## 파일 구조

```
mac/
  Project.swift                   Tuist 프로젝트. ../ios 대상과 core 패키지를 가져온다
  Tuist.swift
  Config/App.xcconfig             iOS와 같은 방식(Secrets.xcconfig 포함)
  App/Sources/
    GrepMacApp.swift              @main, NSApplicationDelegateAdaptor, 메뉴 막대 전용(LSUIElement)
    MacAppDelegate.swift          창·메뉴·단축키·감시를 조립하는 Composition Root
  Mole/Sources/                   (FeatureMacMole) 두더지 창
    MoleController.swift          MoleState + MoleLogic + 카드 타이머 + 할 일 실행
    MoleView.swift                SwiftUI 두더지 그림과 카드
    MolePanel.swift               NSPanel(항상 위, 투명, 비활성) + 끌어다 놓기 받기
  Mole/Tests/
  Platform/Sources/               (GrepMacPlatform) OS 어댑터. 순수 계산은 따로 둔다
    MolePlacement.swift           자리 계산(순수 함수)
    MoleSettings.swift            설정과 두더지 자리 저장(UserDefaults)
    MacDropSaver.swift            놓은 것을 ItemsAPI로 저장해 MoleDropResult로 합침
    ClipboardLinkWatcher.swift    changeCount 주기 읽기 + 링크 판단
    GlobalShortcut.swift          Carbon 단축키
    LoginItem.swift               SMAppService.mainApp
    FullScreenWatcher.swift       앞 앱 전체 화면 감지
    StatusMenu.swift              NSStatusItem 메뉴
  Platform/Tests/
.github/workflows/mac-dmg.yml
docs/adr/ADR-NNNN-mac-app-swift-native.md (다음 번호)
```

iOS 쪽 수정: `ios/Project.swift`(UI·Adapter·Platform 대상에 `.macOS` 추가), UIKit을 쓰는 파일 몇 개에 `#if os(iOS)` 분기를 넣고, `LoggedInTabsModel`에 상태 콜백을 더한다.

---

### Task 1: ADR과 두더지 자리 계산

**Files:**
- Create: `docs/adr/ADR-NNNN-mac-app-swift-native.md (다음 번호)`. `docs/adr/README.md` 표에 한 줄을 더한다
- Create: `mac/Platform/Sources/MolePlacement.swift`
- Test: `mac/Platform/Tests/MolePlacementTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public struct MolePlacement: Sendable {
      public static let edgeMargin: CGFloat = 24
      public static let snapDistance: CGFloat = 48
      /// [areas]는 화면 작업 영역(visibleFrame), 첫 번째가 주 화면. 좌표는 AppKit(왼쪽 아래 원점).
      public static func restore(saved: CGPoint?, size: CGSize, areas: [CGRect]) -> CGPoint
      public static func snap(_ origin: CGPoint, size: CGSize, areas: [CGRect]) -> CGPoint
      /// 카드를 두더지 오른쪽에 열 수 있으면 .right, 오른쪽 공간이 카드 폭보다 좁으면 .left
      public static func cardSide(moleFrame: CGRect, areas: [CGRect], cardWidth: CGFloat) -> CardSide
  }
  public enum CardSide: Sendable { case left, right }
  ```

- [ ] **Step 1: 맥 ADR 작성** (`docs:adr-manager` 스킬). 결정: 맥은 Tauri+웹 대신 Swift 네이티브로 간다. 두더지는 `FeatureDesktop`을 직접 부르고, 빠른 창은 iOS SwiftUI 모듈에 macOS 대상을 더해 재사용한다. 대안 표에는 (a) Windows처럼 Tauri로 배포 웹 띄우기, (b) Mac Catalyst, (c) 맥 전용 화면을 새로 짜기를 넣는다. ADR-0019는 맥에 한해 대체된다고 적는다. `bash Scripts/check-docs.sh` 통과.
- [ ] **Step 2: 실패하는 테스트 작성.** 값은 placement.rs와 같다. 화면 `CGRect(x:0,y:0,w:1440,h:875)`, 크기 `350×110` 기준:
  - `저장한자리가없을때_복원하면_주화면오른쪽아래인지` → `(1440-350-24, 0+24) = (1066, 24)` (AppKit 좌표라 아래가 y 최소)
  - `저장한자리가어느화면에도없을때_복원하면_주화면오른쪽아래인지` → saved `(5000, 5000)` → `(1066, 24)`
  - `가장자리에서48보다가까울때_붙이면_여백24로붙는지` → `(60, 400)` → `(24, 400)`
  - `화면밖으로나갔을때_붙이면_안으로당겨지는지` → `(-100, 2000)` → `(24, 875-110-24)`
  - `오른쪽공간이카드폭보다좁을때_카드쪽은왼쪽인지` → moleFrame x=1300 → `.left`
- [ ] **Step 3: 실패 확인.** `cd mac && tuist test GrepMacPlatformTests` → 심볼 없음으로 FAIL. Task 2의 프로젝트 골격이 없으면 이 Task에서 `mac/Project.swift`에 `GrepMacPlatform`·`GrepMacPlatformTests` 대상만 먼저 만든다.
- [ ] **Step 4: 구현.** placement.rs의 `snap`·`default_position`·`on_some_monitor`를 옮긴다. 좌표가 AppKit 기준이라 "아래"는 `area.minY + edgeMargin`이다.
- [ ] **Step 5: 통과 확인** 같은 명령으로 PASS.
- [ ] **Step 6: 커밋** `feat: 맥 앱 ADR과 두더지 자리 계산`

### Task 2: iOS 화면 모듈을 macOS에서도 빌드하고 빠른 창 띄우기

**Files:**
- Modify: `ios/Project.swift`. `uiTarget`·`adapterTarget`·`platformTarget`·`FeatureLoggedInAdapter`의 `destinations`를 `[.iPhone, .iPad, .mac]`로, `deploymentTargets`를 `.multiplatform(iOS: "17.0", macOS: "14.0")`로 바꾼다. Example·Tests·ShareExtension·Grep 앱은 그대로 둔다
- Modify: UIKit을 쓰는 곳에 `#if os(iOS)` 분기를 넣는다. `ios/Platform/Sources/PasteboardClipboardPort.swift`(맥은 `NSPasteboard.general`), `AuthWebSessionRunner.swift`(맥 presentation anchor는 `NSApp.keyWindow ?? ASPresentationAnchor()`), `ios/Features/Terminal/UI/TerminalOriginalPreviewView.swift`, 그리고 `navigationBarTitleDisplayMode`·`topBar*`·`keyboardType`·`textInputAutocapitalization`를 쓰는 UI 파일 5개(`ArchiveLayoutViews`, `TerminalCommandBar`, `TerminalLineMenuSheet`, `TerminalReviseForm`, `TerminalOriginalPreviewView`)
- Create: `mac/Project.swift`, `mac/Tuist.swift`, `mac/Config/App.xcconfig`, `mac/App/Sources/GrepMacApp.swift`, `mac/App/Sources/MacAppDelegate.swift`
- Modify: `ios/Features/LoggedIn/Adapter/LoggedInTabsModel.swift`. 상태 콜백 추가

**Interfaces:**
- Produces:
  - `LoggedInTabsModel.onStatus: (@MainActor (Int, Int) -> Void)?`. `updateTerminalContext(itemCount:pickedNumbers:)`에서 `itemCount`가 nil이 아니면 `(itemCount, pickedNumbers.count)`로 부른다. 웹 `adapter.tsx:61`과 같다. `LoggedInTabsComposer`가 이 콜백을 넘길 수 있게 init 인자 `onStatus`를 더한다(기본값 nil, iOS 앱은 바꾸지 않는다).
  - `MacAppDelegate.showQuick()`, `toggleQuick()`. 빠른 창은 `NSWindow`(크기 조절 가능, 닫으면 숨김) 안에 `NSHostingView(RIBSlotView(slot: launcher.host.slot))`를 둔다. 자리는 두더지 위 8pt.
  - `AppLauncher`는 iOS `GrepIOSApp.swift`의 것을 그대로 쓰지 않는다. 맥판 `MacAppLauncher`를 `mac/App/Sources/`에 두고, `PlatformServices`(iOS `GrepPlatform` 구현)와 `AppViewFactory`를 같은 방식으로 조립한다.
- 프로젝트 구성 결정: `mac/Project.swift`는 `ios` 대상을 `.project(target: "FeatureLoggedInAdapter", path: "../ios")`처럼 가져오고, 같은 로컬 패키지 목록에 `../core/Features/Desktop`을 더한다. **`tuist generate`가 두 프로젝트의 중복 패키지 참조를 거부하면** 맥 대상을 `ios/Project.swift`로 옮기고 `sources: ["../mac/..."]`로 가리킨다(폴더는 `mac/` 그대로).

- [ ] **Step 1: 실패하는 테스트 작성** `ios/Features/LoggedIn/Tests/LoggedInTabsModelTests.swift`에 `자료수와고른번호가바뀌었을때_onStatus가자료수와고른수로불리는지`를 넣는다(itemCount 12, picked [3,5] → `(12, 2)`). `자료수를모를때_onStatus는불리지않는지`도 넣는다.
- [ ] **Step 2: 실패 확인** `cd ios && tuist generate --no-open && tuist test FeatureLoggedInAdapterTests` → FAIL
- [ ] **Step 3: `onStatus` 구현**한 뒤 같은 명령으로 PASS
- [ ] **Step 4: macOS 대상 추가와 `#if os(iOS)` 분기.** 확인: `cd ios && tuist generate --no-open && xcodebuild -workspace Grep.xcworkspace -scheme FeatureTerminalAdapter -destination 'platform=macOS' build -quiet` 성공. `FeatureLoggedInAdapter`·`GrepPlatform`도 같은 방식으로 빌드한다. iOS 쪽은 CI와 같은 `tuist test --no-selective-testing --device "iPhone 16"`로 깨지지 않았는지 확인한다.
- [ ] **Step 5: 맥 앱 골격.** `Info.plist`에 `LSUIElement = YES`(독 아이콘 없음). 시작하면 빠른 창을 숨긴 채 만들고 로그인 화면이 RIB 트리로 뜨는지 본다. 확인: `cd mac && tuist generate --no-open && xcodebuild -workspace GrepMac.xcworkspace -scheme GrepMac -destination 'platform=macOS' build -quiet` 성공. 앱을 실행해 `showQuick()`으로 로그인 화면이 보이는지 확인한다.
- [ ] **Step 6: 폭 기준 배치(COM-011 600·1008) 확인.** iOS 화면이 폭 기준 분기를 갖고 있지 않으면 이 Task에서 고치지 않는다. 빠른 창 기본 크기를 600 미만(`440×640`)으로 두고 최소 크기도 정해 iOS 배치가 그대로 쓰이게 한다. 넓힐 때의 배치는 COM-011을 읽고 별도 이슈로 낸다.
- [ ] **Step 7:** `bash Scripts/check-architecture.sh` 통과. 위반이 나면 `docs/architecture.md`에 `mac/` 규칙을 더한다.
- [ ] **Step 8: 커밋** `feat: iOS 화면을 macOS에서 빌드하고 맥 빠른 창 띄우기`

### Task 3: 설정과 두더지 자리 저장

**Files:**
- Create: `mac/Platform/Sources/MoleSettings.swift`
- Test: `mac/Platform/Tests/MoleSettingsTests.swift`

**Interfaces:**
- Produces:
  ```swift
  @MainActor public final class MoleSettings {
      public init(defaults: UserDefaults)
      public var clipboardLinks: Bool          // 키 "clipboardLinks", 기본 false
      public var autostartInitialized: Bool    // 키 "autostartInitialized", 기본 false
      public var molePosition: CGPoint?        // 키 "molePosition" = ["x": Double, "y": Double]
  }
  ```
- [ ] **Step 1: 테스트** (`UserDefaults(suiteName: UUID().uuidString)!` 사용) `설정이없을때_읽으면_복사한링크알림은꺼져있는지`, `자리를저장했을때_다시읽으면_같은자리인지`, `자리값이깨져있을때_읽으면_nil인지`
- [ ] **Step 2: 실패 확인** `cd mac && tuist test GrepMacPlatformTests` → FAIL
- [ ] **Step 3: 구현**한 뒤 **Step 4: 통과 확인**
- [ ] **Step 5: 커밋** `feat: 맥 두더지 설정과 자리 저장`

### Task 4: 두더지 창(패널·카드·클릭 통과)

**Files:**
- Create: `mac/Mole/Sources/MoleController.swift`, `MoleView.swift`, `MolePanel.swift`
- Test: `mac/Mole/Tests/MoleControllerTests.swift`
- Modify: `mac/Project.swift`. `FeatureMacMole` 대상(의존: `DesktopDomain`, `GrepMacPlatform`)과 테스트 대상

**Interfaces:**
- Consumes: `MoleLogic`, `MoleState`, `MoleEvent`, `MoleEffect`, `MoleCard`(core `DesktopDomain`). `MolePlacement`, `MoleSettings`(Task 1·3)
- Produces:
  ```swift
  @MainActor public protocol MoleEffectHandler: AnyObject {
      func lookUpLink(_ link: String) async -> MoleLinkLookup
      func saveText(_ text: String) async -> MoleDropResult?   // nil이면 로그인 전
      func openQuick()
  }
  @MainActor @Observable public final class MoleController {
      public init(logic: MoleLogic = MoleLogic(), handler: any MoleEffectHandler, sleeper: any Sleeper)
      public private(set) var card: MoleCard?
      public func send(_ event: MoleEvent)
  }
  ```
  `send`는 `logic.reduce` 결과로 상태를 바꾼다. 카드에 `closeAfterMs`가 있으면 `sleeper`로 기다린 뒤 `.cardExpired(id:)`를 보낸다. 할 일은 이렇게 처리한다. `lookUpLink`는 결과를 `.linkLookedUp`으로 되돌려 보낸다. `saveText`는 nil이면 `.dropUnavailable`, 값이 있으면 `.dropFinished`를 보낸다. `openQuick`은 handler에 넘긴다. `Sleeper`는 core `GrepCore`의 것을 쓰고, 테스트에서는 `GrepCoreTesting`의 가짜를 쓴다.
  - `MolePanel`: `NSPanel(styleMask: [.borderless, .nonactivatingPanel])`, `level = .floating`, `isOpaque = false`, `backgroundColor = .clear`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`, `hidesOnDeactivate = false`. 크기 350×110. 두더지를 끌어서 옮길 수 있게 `isMovableByWindowBackground = true`로 둔다. 옮긴 뒤 400ms 동안 더 움직이지 않으면 `MolePlacement.snap` 결과로 자리를 맞추고 `MoleSettings.molePosition`에 저장한다.
  - 클릭 통과: 50ms마다 마우스 위치가 두더지 그림 영역이나 카드 영역에 있는지 보고 `ignoresMouseEvents`를 바꾼다(card.rs `over_hit_area`와 같은 판정). 같은 타이머가 마우스가 들어오고 나가는 것을 보고 `.hoverChanged`를 보낸다.
  - `MoleView`: Windows 두더지(`web/features/desktop-mole/mole-screen.tsx`)와 같은 배치로 그린다. 카드는 `CardSide`에 따라 왼쪽이나 오른쪽에 둔다. 두더지 그림은 웹에서 쓰는 이미지 자산을 `mac/App/Resources`로 복사해 쓴다.

- [ ] **Step 1: 테스트 작성** (가짜 handler와 가짜 sleeper)
  - `결과카드를받았을때_3초가지나면_카드가닫히는지`: `.dropFinished(saved:1…)` 뒤 sleeper를 3000ms 진행하면 `card == nil`
  - `카드가바뀐뒤_옛타이머가끝나면_새카드는남는지`: 결과 카드 뒤 1000ms에 `.shortcutFailed("x")`를 보내고, 3000ms 지점에서 새 카드가 남는다
  - `담기버튼을눌렀을때_saveText가불리고결과카드가뜨는지`: `.clipboardLink` → handler가 `.notSaved` → 버튼 0 → handler.saveText 호출, 결과 카드의 tone `.ok`
  - `로그인전에담기를눌렀을때_로그인카드가뜨는지`: saveText가 nil → 카드 title이 `MoleCopy.loginNeeded.first`
- [ ] **Step 2: 실패 확인** `cd mac && tuist test FeatureMacMoleTests` → FAIL
- [ ] **Step 3: `MoleController` 구현**한 뒤 **Step 4: 통과 확인**
- [ ] **Step 5: `MolePanel`·`MoleView`를 만들고 `MacAppDelegate`에 잇는다.** `MoleEffectHandler` 구현은 `MacAppDelegate`가 맡는다. `openQuick`은 `showQuick()`이고, `lookUpLink`·`saveText`는 Task 5의 `MacDropSaver`에 넘긴다. Task 5 전까지는 `.unknown`과 nil을 돌려준다. `LoggedInTabsModel.onStatus`를 `.statusChanged(MoleStatus(...))`로 잇는다. 확인: 앱을 실행해 두더지가 오른쪽 아래에 뜨는지, 마우스를 올리면 카드가 뜨는지, 두더지 밖은 클릭이 아래 창으로 가는지, 끌어서 놓으면 가장자리에 붙고 다시 켜도 그 자리인지 본다.
- [ ] **Step 6: 커밋** `feat: 맥 두더지 창과 카드`

### Task 5: 끌어다 놓기 저장과 링크 찾기

**Files:**
- Create: `mac/Platform/Sources/MacDropSaver.swift`
- Test: `mac/Platform/Tests/MacDropSaverTests.swift`
- Modify: `mac/Mole/Sources/MolePanel.swift`. `registerForDraggedTypes([.fileURL, .URL, .string])`, `draggingEntered` → `.dragEntered`, `draggingExited` → `.dragLeft`, `performDragOperation` → `.dropSaving` 다음 저장

**Interfaces:**
- Consumes: `ItemsAPI.save(_:transport:accessToken:idempotencyKey:)`, `ItemsAPI.createUpload(fileName:size:transport:accessToken:)`(core `GrepData`), `ShareFileUploading`(iOS `GrepPlatform`, 파일 올리기에 그대로 쓴다)
- Produces:
  ```swift
  public enum DroppedThing: Equatable, Sendable { case file(URL), link(String), text(String) }
  @MainActor public final class MacDropSaver {
      public init(transport: any HTTPTransport, accessToken: @escaping @MainActor () async -> String?, uploader: any ShareFileUploading)
      /// 토큰이 없으면 nil(→ dropUnavailable). 하나씩 저장하고 결과를 합친다.
      public func save(_ things: [DroppedThing]) async -> MoleDropResult?
      public func lookUp(_ link: String) async -> MoleLinkLookup
  }
  ```
  결과 합치기: `.saved` → saved+1, `.duplicate(item)` → already+1과 `alreadyNumbers.append(item.number)`, `.inTrash` → inTrash+1, `.failed(f)` → `failures.append(f)`. `.sessionExpired`이면 그 자리에서 멈추고 nil을 돌려준다. `.cancelled`는 `.failed(.serverError)`로 센다. 끌어온 글이 `ClipboardLinkWatcher.asLink`(Task 7)로 링크이면 `.link`로 보낸다. 파일 크기는 `URLResourceValues.fileSize`로 잰다.
  `lookUp`은 웹 `link-lookup.ts`가 부르는 것과 같은 서버 찾기를 core API로 한다. core에 그 API가 없으면 `.unknown`을 돌려준다. 그러면 정책대로 묻는다(COM-003 규칙 5). 없는 API는 이 Task에서 만들지 않고 후속 이슈로 낸다.

- [ ] **Step 1: 테스트 작성** (core `GrepCoreTesting`의 가짜 `HTTPTransport`, 가짜 uploader)
  - `로그인전일때_놓으면_dropUnavailable인지` → 토큰 nil이면 `save`가 nil
  - `링크두개를놓았을때_하나가이미있으면_already와번호가담기는지` → `(saved:1, already:1, alreadyNumbers:[7])`
  - `섞어놓았을때_하나가실패하면_나머지는저장되고합쳐지는지` → 파일(413 응답) + 링크 + 글 → `saved:2, failures:[.tooLarge]`
  - `세션이끝났을때_놓으면_nil인지`
- [ ] **Step 2: 실패 확인** `cd mac && tuist test GrepMacPlatformTests` → FAIL
- [ ] **Step 3: 구현**한 뒤 **Step 4: 통과 확인**
- [ ] **Step 5: `MolePanel`과 `MacAppDelegate` handler에 잇기.** 확인: 로그인한 뒤 Finder에서 파일, Safari에서 링크를 두더지에 놓으면 결과 카드가 뜨고, 빠른 창 보관함에 나타나는지 본다.
- [ ] **Step 6: 커밋** `feat: 맥 두더지에 끌어다 놓아 저장`

### Task 6: 메뉴 막대, 단축키, 켤 때 시작, 숨기기, 전체 화면

**Files:**
- Create: `mac/Platform/Sources/StatusMenu.swift`, `GlobalShortcut.swift`, `LoginItem.swift`, `FullScreenWatcher.swift`
- Test: `mac/Platform/Tests/GlobalShortcutTests.swift`, `mac/App/Tests/MacAppDelegateTests.swift`(필요한 범위만)

**Interfaces:**
- Produces:
  ```swift
  public struct HotKey: Equatable, Sendable { public let keyCode: UInt32; public let modifiers: UInt32
      public static let quickDefault: HotKey   // Cmd+Shift+G (kVK_ANSI_G, cmdKey|shiftKey) — #317 PO 확인 전
  }
  @MainActor public protocol HotKeyRegistering { func register(_ key: HotKey, handler: @escaping @MainActor () -> Void) -> OSStatus }
  @MainActor public final class GlobalShortcut {
      public init(registrar: any HotKeyRegistering = CarbonHotKeyRegistrar())
      /// 성공하면 nil, 실패하면 카드에 쓸 이유 문구
      public func start(_ key: HotKey, onPress: @escaping @MainActor () -> Void) -> String?
  }
  public protocol LoginItemControlling { var isEnabled: Bool { get }; func setEnabled(_ on: Bool) throws }
  ```
  처음 실행할 때 `autostartInitialized`가 false이면 켤 때 시작을 켜고(`SMAppService.mainApp.register()`) `.autostartEnabled`를 보낸다(lib.rs `enable_autostart_once`). `1시간 숨기기`는 `.hiding`을 보내고 3초 뒤 패널을 숨긴다. 60분 뒤나 `다시 보이기`로 다시 보인다. 전체 화면 감지는 2초마다 앞 앱의 창 목록(`CGWindowListCopyWindowInfo`, `.optionOnScreenOnly`)에서 화면 크기와 같은 layer 0 창이 있는지 보고, 있으면 두더지를 숨긴다. 숨기기 상태와 따로 센다.
- [ ] **Step 1: 테스트** `단축키등록이실패하면_shortcutFailed를보내는지`: 가짜 registrar가 `eventHotKeyExistsErr`를 돌려주면 `start`가 nil이 아닌 문구를 준다. 이 문구를 `MoleController.send(.shortcutFailed)`로 넘기는지는 `MacAppDelegateTests`에서 본다. 처음 실행 테스트는 `처음실행일때_켤때시작을한번만켜는지`(가짜 `LoginItemControlling`, 두 번째 실행에서는 부르지 않음).
- [ ] **Step 2: 실패 확인** `cd mac && tuist test` → FAIL
- [ ] **Step 3: 구현**한 뒤 **Step 4: 통과 확인**
- [ ] **Step 5: 수동 확인.** 메뉴 막대 6개 항목이 정해진 문구와 순서로 나오는지, `Cmd+Shift+G`로 빠른 창이 열리고 닫히는지, 앞 앱을 전체 화면으로 바꾸면 2초 안에 두더지가 숨는지 본다.
- [ ] **Step 6: 커밋** `feat: 맥 메뉴 막대와 단축키, 켤 때 시작`

### Task 7: 복사한 링크 알림

**Files:**
- Create: `mac/Platform/Sources/ClipboardLinkWatcher.swift`
- Test: `mac/Platform/Tests/ClipboardLinkWatcherTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public protocol PasteboardReading { var changeCount: Int { get }; func string() -> String?; var types: [NSPasteboard.PasteboardType] { get } }
  @MainActor public final class ClipboardLinkWatcher {
      public static let interval: Duration = .seconds(1)   // #317 PO 확인 전(COM-003 규칙 9와 부딪힘)
      public static func asLink(_ text: String) -> String?
      public init(pasteboard: any PasteboardReading, sleeper: any Sleeper, isOn: @escaping @MainActor () -> Bool, onLink: @escaping @MainActor (String) -> Void)
      public func start(); public func stop()
  }
  ```
  `asLink`는 clipboard.rs `as_link`와 같은 규칙이다(앞뒤 공백을 빼면 `http(s)://`로 시작하는 한 덩어리). 비밀번호 관리자가 표시한 내용(`org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`)은 읽지 않는다. clipboard.rs `excluded_from_monitoring`에 해당한다. `isOn()`이 false이면 changeCount만 따라가고 내용은 읽지 않는다. 메뉴의 `복사한 링크 알림` 체크를 `MoleSettings.clipboardLinks`와 잇는다.
- [ ] **Step 1: 테스트** (clipboard.rs 테스트 문자열 그대로) `글속에링크가섞였을때_링크로보지않는지`(`"이거 봐 https://example.com/a"` → nil), `링크만있을때_앞뒤공백을빼고링크인지`, `숨김표시가있을때_읽지않는지`, `알림이꺼져있을때_내용을읽지않는지`(가짜 pasteboard의 `string()` 호출 수 0)
- [ ] **Step 2: 실패 확인** → **Step 3: 구현** → **Step 4: 통과 확인** (`cd mac && tuist test GrepMacPlatformTests`)
- [ ] **Step 5: 잇기와 수동 확인.** 메뉴에서 알림을 켜고 Safari 주소를 복사하면 `복사한 링크 담기?` 카드가 8초 뜨는지 본다.
- [ ] **Step 6: 커밋** `feat: 맥 복사한 링크 알림(PO 확인 전 임시)`

### Task 8: `.dmg` 빌드 워크플로와 CI 테스트

**Files:**
- Create: `.github/workflows/mac-dmg.yml`
- Modify: `.github/workflows/ci.yml`. iOS 잡(`macos-15`) 다음에 `cd mac && tuist generate --no-open && tuist test --no-selective-testing`을 더한다
- Modify: `mac/README.md`(새로 만든다). 빌드 방법과 첫 실행 경고 넘기기(우클릭 → 열기, 또는 `xattr -dr com.apple.quarantine`)

**Interfaces:**
- 워크플로 트리거는 `desktop-windows.yml`과 같게 맞춘다(먼저 그 파일을 읽는다). 단계: Xcode 선택(ci.yml과 같은 방식) → `brew install --cask tuist` → `xcodebuild -workspace GrepMac.xcworkspace -scheme GrepMac -configuration Release -archivePath build/GrepMac.xcarchive archive CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO` → `hdiutil create -volname 그렙 -srcfolder <app> -ov -format UDZO Grep.dmg` → `actions/upload-artifact`(이름 `Grep-mac-dmg`). 태그 릴리스에 붙이는 방식은 Windows 워크플로를 따른다.
- [ ] **Step 1:** 워크플로를 작성하고 브랜치에서 `workflow_dispatch`로 돌린다. 명령: `gh workflow run mac-dmg.yml --ref feat/mac-desktop-app`, 그다음 `gh run watch`. 성공 조건은 `Grep-mac-dmg` 아티팩트가 생기는 것이다.
- [ ] **Step 2:** 받은 `.dmg`를 열고 앱을 실행해 두더지가 뜨는지 확인한다.
- [ ] **Step 3:** `bash Scripts/check-docs.sh`, `bash Scripts/check-architecture.sh` 통과
- [ ] **Step 4: 커밋** `ci: 맥 .dmg 빌드와 맥 테스트를 CI에 넣기`

---

## 이 계획에서 하지 않는 것

- #317 PO 질문 1~3의 결론 반영. 임시값은 Global Constraints에 모았다. 답이 오면 상수와 정책만 바꾼다.
- 빠른 창을 600·1008 이상으로 넓혔을 때의 배치(Task 2 Step 6에서 별도 이슈로 낸다).
- core에 없는 "이미 저장한 링크 찾기" API(Task 5에서 `.unknown`으로 둔다).
