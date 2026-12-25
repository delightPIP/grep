// swift-tools-version: 6.0
import PackageDescription

// 공유 코어의 바닥 패키지(ADR-WEB-007, ADR-0029). 피처 패키지가 모두 이 패키지를 의존한다.
// 계층 먼저, 그 안에서 업무 영역(또는 기술)으로 나눈다. 모듈 이름은 `<영역><계층>`, 자리는 `<계층>/<영역>/Sources`다.
//   Domain          값·규칙·Repository 계약. 플랫폼·RIBs를 모른다. CommonDomain은 여러 영역이 함께 쓰는 결과 값
//   Data            Repository 구현. 공용 GrepData(서버 API 클라이언트)는 5단계에서 영역 DataSource로 나눈다
//   Infrastructure  플랫폼이 구현해 주입하는 기술(시간 등)
//   Testing         계약의 가짜 구현
//   GrepCore        플랫폼이 구현하는 포트(Ports/)

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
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
    module("Domain", "Auth"),
    tests("Domain", "Auth"),
    module("Domain", "Item", "CommonDomain"),
    tests("Domain", "Item"),
    module("Domain", "Bundle", "CommonDomain", "ItemDomain"),
    module("Domain", "Connection", "CommonDomain"),
    module("Domain", "Handoff", "CommonDomain", "ItemDomain"),
    module("Domain", "Search", "BundleDomain", "CommonDomain", "ItemDomain"),
    module("Domain", "Account", "AuthDomain", "CommonDomain", "ConnectionDomain"),
    module("Domain", "Terminal", "BundleDomain", "ItemDomain", "SearchDomain"),
]

let dataTargets: [Target] = [
    .target(
        name: "GrepData",
        dependencies: [
            "BundleDomain", "CommonDomain", "ConnectionDomain", "GrepCore", "HandoffDomain", "ItemDomain",
            "SearchDomain",
        ],
        path: "Data/Sources"
    ),
    .testTarget(name: "GrepDataTests", dependencies: ["GrepCoreTesting", "GrepData", "ItemDomain"], path: "Data/Tests"),
    module(
        "Data", "Account", "AccountDomain", "AuthDomain", "CommonDomain", "ConnectionDomain", "GrepCore", "GrepData"
    ),
    tests("Data", "Account", "CommonDomain", "GrepCore", "GrepCoreTesting"),
    module("Data", "Bundle", "BundleDomain", "GrepCore", "GrepData"),
    tests("Data", "Bundle", "BundleDomain", "GrepCoreTesting"),
    module("Data", "Connection", "ConnectionDomain", "GrepCore", "GrepData"),
    tests("Data", "Connection", "ConnectionDomain", "GrepCore", "GrepCoreTesting"),
    module("Data", "Handoff", "GrepCore", "GrepData", "HandoffDomain"),
    tests("Data", "Handoff", "GrepCoreTesting", "HandoffDomain"),
    module("Data", "Item", "GrepCore", "GrepData", "ItemDomain"),
    tests("Data", "Item", "GrepCoreTesting", "ItemDomain"),
    module(
        "Data", "Search", "BundleDomain", "CommonDomain", "GrepCore", "GrepData", "ItemDomain", "SearchDomain",
        "TimeInfrastructure"
    ),
    tests("Data", "Search", "GrepCoreTesting", "GrepData", "SearchDomain"),
]

let infrastructureTargets: [Target] = [
    .target(name: "GrepCore", dependencies: [ribs, ribsChannel, "AuthDomain", "ItemDomain"], path: "Ports/Sources"),
    module("Infrastructure", "Time"),
]

let testingTargets: [Target] = [
    .target(
        name: "GrepCoreTesting",
        dependencies: [
            ribs, "AuthDomain", "GrepCore", "ItemDomain",
        ],
        path: "Testing/Sources"
    ),
    module("Testing", "Account", "AccountDomain", "CommonDomain", "ConnectionDomain"),
    module("Testing", "Bundle", "BundleDomain"),
    module("Testing", "Connection", "ConnectionDomain"),
    module("Testing", "Handoff", "HandoffDomain"),
    module("Testing", "Item", "ItemDomain"),
    module("Testing", "Search", "BundleDomain", "CommonDomain", "SearchDomain"),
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
