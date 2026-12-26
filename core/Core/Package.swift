// swift-tools-version: 6.0
import PackageDescription

// 공유 코어의 바닥 패키지(ADR-WEB-007, ADR-0029). 피처 패키지가 모두 이 패키지를 의존한다.
// 계층 먼저, 그 안에서 업무 영역(또는 기술)으로 나눈다. 모듈 이름은 `<영역><계층>`, 자리는 `<계층>/<영역>/Sources`다.
//   Domain          값·규칙·Repository 계약. 플랫폼·RIBs를 모른다. CommonDomain은 여러 영역이 함께 쓰는 결과 값
//   Data            Repository 구현, DataSource 계약, DTO. CommonData는 여러 영역이 함께 쓰는 응답 값과 원격 오류
//   Infrastructure  DataSource 구현과 플랫폼이 구현해 주입하는 기술(HTTP 전송·로그인·클립보드·파일·기록·시간)
//   Testing         계약의 가짜 구현

/// 셸 기능 표시(`ShellProvided`)와 오류 규칙(`ShellCallError`). 포트를 채널로 부르는 플랫폼(웹·Android)이 쓴다(ADR-0024).
let ribsChannel: Target.Dependency = .product(name: "RIBsChannel", package: "carti-RIBs-Swift")

/// `<계층>/<영역>/Sources`의 모듈 `<영역><계층>`.
func module(_ layer: String, _ area: String, _ dependencies: Target.Dependency...) -> Target {
    .target(name: area + layer, dependencies: dependencies, path: "\(layer)/\(area)/Sources")
}

/// 그 모듈의 테스트 `<영역><계층>Tests`. 자기 모듈은 적지 않아도 의존한다.
func tests(_ layer: String, _ area: String, _ dependencies: Target.Dependency...) -> Target {
    .testTarget(
        name: "\(area)\(layer)Tests",
        dependencies: [.byName(name: area + layer)] + dependencies,
        path: "\(layer)/\(area)/Tests"
    )
}

let domainTargets: [Target] = [
    module("Domain", "Common"),
    tests("Domain", "Common"),
    module("Domain", "Auth"),
    tests("Domain", "Auth", "AuthTesting"),
    module("Domain", "Item", "CommonDomain"),
    tests("Domain", "Item", "CommonDomain", "ItemTesting"),
    module("Domain", "Bundle", "CommonDomain", "ItemDomain"),
    tests("Domain", "Bundle", "BundleTesting"),
    module("Domain", "Connection", "CommonDomain"),
    tests("Domain", "Connection", "ConnectionTesting"),
    module("Domain", "Handoff", "CommonDomain", "ItemDomain"),
    tests("Domain", "Handoff", "HandoffTesting"),
    module("Domain", "Search", "BundleDomain", "CommonDomain", "ItemDomain"),
    tests("Domain", "Search", "BundleDomain", "CommonDomain", "SearchTesting"),
    module("Domain", "Account", "AuthDomain", "CommonDomain", "ConnectionDomain"),
    tests(
        "Domain", "Account", "AccountTesting", "AuthDomain", "AuthTesting", "CommonDomain", "ConnectionDomain",
        "ConnectionTesting"
    ),
    module("Domain", "Terminal", "BundleDomain", "ItemDomain", "SearchDomain"),
    tests("Domain", "Terminal", "TerminalTesting", "TimeTesting"),
]

let dataTargets: [Target] = [
    module("Data", "Common", "CommonDomain", "ItemDomain"),
    tests("Data", "Common", "CommonDomain", "ItemDomain"),
    module(
        "Data", "Account", "AccountDomain", "AuthDomain", "CommonData", "CommonDomain", "ConnectionDomain"
    ),
    tests(
        "Data", "Account", "AccountDomain", "AccountTesting", "CommonData", "CommonDomain", "ConnectionDomain",
        "ConnectionTesting"
    ),
    module("Data", "Bundle", "BundleDomain", "CommonData"),
    tests("Data", "Bundle", "BundleDomain", "BundleTesting", "CommonData", "CommonDomain"),
    module("Data", "Connection", "CommonData", "ConnectionDomain"),
    tests("Data", "Connection", "CommonData", "CommonDomain", "ConnectionDomain", "ConnectionTesting", "TimeTesting"),
    module("Data", "Handoff", "CommonData", "HandoffDomain", "ItemDomain"),
    tests("Data", "Handoff", "CommonData", "CommonDomain", "HandoffDomain", "HandoffTesting"),
    module("Data", "Item", "CommonData", "ItemDomain"),
    tests("Data", "Item", "CommonData", "CommonDomain", "ItemDomain", "ItemTesting"),
    module("Data", "Search", "BundleDomain", "CommonData", "CommonDomain", "SearchDomain"),
    tests(
        "Data", "Search", "BundleDomain", "BundleTesting", "CommonData", "CommonDomain", "SearchDomain", "SearchTesting"
    ),
]

let infrastructureTargets: [Target] = [
    module("Infrastructure", "Account", "AccountData", "CommonData", "NetworkInfrastructure"),
    tests(
        "Infrastructure", "Account", "AccountData", "AccountDomain", "CommonDomain", "ConnectionData", "ConnectionDomain",
        "ConnectionInfrastructure", "NetworkInfrastructure", "NetworkTesting", "TimeTesting"
    ),
    module("Infrastructure", "Auth", ribsChannel, "AuthDomain", "NetworkInfrastructure"),
    tests("Infrastructure", "Auth", "AuthDomain", "AuthTesting", "NetworkInfrastructure", "TimeTesting"),
    module("Infrastructure", "Bundle", "BundleData", "CommonData", "NetworkInfrastructure"),
    tests(
        "Infrastructure", "Bundle", "BundleData", "BundleDomain", "ItemDomain", "NetworkInfrastructure", "NetworkTesting",
        "TimeTesting"
    ),
    module("Infrastructure", "Clipboard", ribsChannel),
    module("Infrastructure", "Connection", "CommonData", "ConnectionData", "NetworkInfrastructure"),
    tests(
        "Infrastructure", "Connection", "CommonDomain", "ConnectionData", "ConnectionDomain", "NetworkInfrastructure",
        "NetworkTesting", "TimeTesting"
    ),
    module("Infrastructure", "File", ribsChannel),
    tests("Infrastructure", "File"),
    module("Infrastructure", "History", ribsChannel),
    module(
        "Infrastructure", "Handoff", "ClipboardInfrastructure", "CommonData", "HandoffData", "HandoffDomain",
        "NetworkInfrastructure"
    ),
    tests(
        "Infrastructure", "Handoff", "ClipboardTesting", "CommonDomain", "HandoffData", "HandoffDomain", "ItemDomain",
        "NetworkInfrastructure", "NetworkTesting", "TimeTesting"
    ),
    module(
        "Infrastructure", "Item", ribsChannel, "CommonData", "FileInfrastructure", "ItemData", "ItemDomain",
        "NetworkInfrastructure"
    ),
    tests(
        "Infrastructure", "Item", "CommonDomain", "FileInfrastructure", "FileTesting", "ItemData", "ItemDomain",
        "ItemTesting", "NetworkInfrastructure", "NetworkTesting", "TimeTesting"
    ),
    module("Infrastructure", "Network", ribsChannel, "CommonData"),
    tests("Infrastructure", "Network", "CommonData", "NetworkTesting", "TimeTesting"),
    module(
        "Infrastructure", "Search", "CommonData", "CommonDomain", "NetworkInfrastructure", "SearchData", "SearchDomain",
        "TimeInfrastructure"
    ),
    tests(
        "Infrastructure", "Search", "BundleData", "BundleDomain", "BundleInfrastructure", "CommonDomain", "ItemDomain",
        "NetworkInfrastructure", "NetworkTesting", "SearchData", "SearchDomain", "TimeInfrastructure", "TimeTesting"
    ),
    module(
        "Infrastructure", "Terminal", "HistoryInfrastructure", "NetworkInfrastructure", "TerminalDomain",
        "TimeInfrastructure"
    ),
    tests(
        "Infrastructure", "Terminal", "HistoryInfrastructure", "HistoryTesting", "NetworkInfrastructure",
        "NetworkTesting", "TerminalDomain", "TimeTesting"
    ),
    module("Infrastructure", "Time"),
    tests("Infrastructure", "Time"),
]

let testingTargets: [Target] = [
    module(
        "Testing", "Account", "AccountData", "AccountDomain", "CommonData", "CommonDomain", "CommonTesting",
        "ConnectionDomain"
    ),
    module("Testing", "Auth", "AuthDomain", "AuthInfrastructure", "CommonTesting"),
    module("Testing", "Bundle", "BundleData", "BundleDomain", "CommonData", "CommonTesting"),
    module("Testing", "Clipboard", "ClipboardInfrastructure"),
    module("Testing", "Common", "CommonData"),
    module("Testing", "Connection", "CommonData", "CommonTesting", "ConnectionData", "ConnectionDomain"),
    module("Testing", "File", "FileInfrastructure"),
    module("Testing", "Handoff", "CommonData", "CommonTesting", "HandoffData", "HandoffDomain"),
    module("Testing", "History", "HistoryInfrastructure"),
    module("Testing", "Item", "CommonData", "CommonTesting", "ItemData", "ItemDomain", "ItemInfrastructure"),
    module("Testing", "Network", "NetworkInfrastructure", "TimeTesting"),
    module(
        "Testing", "Search", "BundleDomain", "CommonData", "CommonDomain", "CommonTesting", "SearchData", "SearchDomain"
    ),
    module("Testing", "Terminal", "TerminalDomain", "TimeTesting"),
    module("Testing", "Time", "TimeInfrastructure"),
]

let targets = domainTargets + dataTargets + infrastructureTargets + testingTargets

let package = Package(
    name: "GrepCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: targets.filter { !$0.isTest }.map { .library(name: $0.name, targets: [$0.name]) },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
    ],
    targets: targets,
    swiftLanguageModes: [.v6]
)
