// swift-tools-version: 6.0
import PackageDescription

// 공유 코어의 바닥 패키지(ADR-WEB-007, ADR-0017). 피처 패키지가 모두 이 패키지를 의존한다.
//   GrepDomain       도메인 값·규칙·Repository 계약. 플랫폼·RIBs를 모른다(Domain/)
//   GrepCore         플랫폼이 구현해 주입하는 계약(인증·HTTP·클립보드·파일·기록). GrepDomain을 다시 내보낸다(Ports/)
//   GrepData         서버 API 클라이언트와 Repository 구현(Data/)
//   GrepCoreTesting  계약의 가짜 구현과 테스트 도구(Testing/)
//   <영역>Domain·<영역>Data·<영역>Testing  업무 영역 모듈(ADR-0029). Domain/<영역>/, Data/<영역>/, Testing/<영역>/

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
/// 셸 기능 표시(`ShellProvided`)와 오류 규칙(`ShellCallError`). 포트를 채널로 부르는 플랫폼(웹·Android)이 쓴다(ADR-0024).
let ribsChannel: Target.Dependency = .product(name: "RIBsChannel", package: "carti-RIBs-Swift")

let package = Package(
    name: "GrepCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        "GrepDomain", "GrepCore", "GrepData", "GrepCoreTesting",
        "AccountDomain", "AccountData", "AccountTesting", "ConnectionDomain", "ConnectionData", "ConnectionTesting",
        "ItemDomain", "ItemData", "ItemTesting",
        "BundleDomain", "BundleData", "BundleTesting",
        "SearchDomain", "SearchData", "SearchTesting",
        "HandoffDomain", "HandoffData", "HandoffTesting",
        "TerminalDomain",
    ].map { .library(name: $0, targets: [$0]) },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
    ],
    targets: [
        .target(name: "GrepDomain", path: "Domain/Sources"),
        .testTarget(name: "GrepDomainTests", dependencies: ["GrepDomain"], path: "Domain/Tests"),
        .target(name: "GrepCore", dependencies: [ribs, ribsChannel, "GrepDomain"], path: "Ports/Sources"),
        .testTarget(name: "GrepCoreTests", dependencies: ["GrepCore"], path: "Tests"),
        .target(name: "GrepData", dependencies: ["GrepCore", "GrepDomain"], path: "Data/Sources"),
        .target(name: "GrepCoreTesting", dependencies: [ribs, "GrepCore"], path: "Testing/Sources"),
        .testTarget(name: "GrepDataTests", dependencies: ["GrepData", "GrepCore", "GrepCoreTesting"], path: "Data/Tests"),
        .target(name: "AccountDomain", dependencies: ["GrepDomain"], path: "Domain/Account/Sources"),
        .target(name: "AccountData", dependencies: ["AccountDomain", "GrepCore", "GrepData"], path: "Data/Account/Sources"),
        .testTarget(
            name: "AccountDataTests",
            dependencies: ["AccountData", "GrepCore", "GrepCoreTesting"],
            path: "Data/Account/Tests"
        ),
        .target(name: "AccountTesting", dependencies: ["AccountDomain", "GrepDomain"], path: "Testing/Account/Sources"),
        .target(name: "ConnectionDomain", dependencies: ["GrepDomain"], path: "Domain/Connection/Sources"),
        .target(name: "ConnectionData", dependencies: ["ConnectionDomain", "GrepCore", "GrepData"], path: "Data/Connection/Sources"),
        .testTarget(
            name: "ConnectionDataTests",
            dependencies: ["ConnectionData", "ConnectionDomain", "GrepCore", "GrepCoreTesting"],
            path: "Data/Connection/Tests"
        ),
        .target(name: "ConnectionTesting", dependencies: ["ConnectionDomain", "GrepDomain"], path: "Testing/Connection/Sources"),
        .target(name: "ItemDomain", dependencies: ["GrepDomain"], path: "Domain/Item/Sources"),
        .target(name: "ItemData", dependencies: ["ItemDomain", "GrepCore", "GrepData"], path: "Data/Item/Sources"),
        .testTarget(
            name: "ItemDataTests",
            dependencies: ["ItemData", "ItemDomain", "GrepCore", "GrepCoreTesting"],
            path: "Data/Item/Tests"
        ),
        .target(name: "ItemTesting", dependencies: ["ItemDomain", "GrepDomain"], path: "Testing/Item/Sources"),
        .target(name: "BundleDomain", dependencies: ["GrepDomain"], path: "Domain/Bundle/Sources"),
        .target(name: "BundleData", dependencies: ["BundleDomain", "GrepCore", "GrepData"], path: "Data/Bundle/Sources"),
        .testTarget(
            name: "BundleDataTests",
            dependencies: ["BundleData", "BundleDomain", "GrepCore", "GrepCoreTesting"],
            path: "Data/Bundle/Tests"
        ),
        .target(name: "BundleTesting", dependencies: ["BundleDomain", "GrepDomain"], path: "Testing/Bundle/Sources"),
        .target(name: "SearchDomain", dependencies: ["GrepDomain"], path: "Domain/Search/Sources"),
        .target(name: "SearchData", dependencies: ["SearchDomain", "GrepCore", "GrepData"], path: "Data/Search/Sources"),
        .testTarget(
            name: "SearchDataTests",
            dependencies: ["SearchData", "SearchDomain", "GrepCore", "GrepData", "GrepCoreTesting"],
            path: "Data/Search/Tests"
        ),
        .target(name: "SearchTesting", dependencies: ["SearchDomain", "GrepDomain"], path: "Testing/Search/Sources"),
        .target(name: "HandoffDomain", dependencies: ["GrepDomain"], path: "Domain/Handoff/Sources"),
        .target(name: "HandoffData", dependencies: ["HandoffDomain", "GrepCore", "GrepData"], path: "Data/Handoff/Sources"),
        .testTarget(
            name: "HandoffDataTests",
            dependencies: ["HandoffData", "HandoffDomain", "GrepCore", "GrepCoreTesting"],
            path: "Data/Handoff/Tests"
        ),
        .target(name: "HandoffTesting", dependencies: ["HandoffDomain", "GrepDomain"], path: "Testing/Handoff/Sources"),
        .target(name: "TerminalDomain", dependencies: ["GrepDomain"], path: "Domain/Terminal/Sources"),
    ],
    swiftLanguageModes: [.v6]
)
