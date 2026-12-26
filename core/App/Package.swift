// swift-tools-version: 6.0
import PackageDescription

// 조립 모듈(Composition Root). 피처 Impl과 Data 구현을 아는 곳은 여기 하나다.
// 플랫폼(웹·iOS·Android)은 이 패키지의 GrepAppRoot로 앱 트리를 시작한다.

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }
func common(_ name: String) -> Target.Dependency { .product(name: name, package: "Common") }
/// 조립이 구현을 만드는 업무 영역(ADR-0029). 영역마다 `<영역>Domain`을 쓴다.
let areas = ["Account", "Auth", "Bundle", "Connection", "Handoff", "Item", "Search", "Terminal"]
/// Repository 구현이 있는 영역. Auth·Terminal은 서버를 부르지 않아 Infrastructure 구현만 있다.
let dataAreas = ["Account", "Bundle", "Connection", "Handoff", "Item", "Search"]
/// DataSource와 Domain 의존 프로토콜의 구현, 플랫폼에서 받아 넘기는 포트.
let infrastructures = [
    "Account", "Auth", "Bundle", "Clipboard", "Connection", "File", "Handoff", "History", "Item", "Network", "Search",
    "Terminal", "Time",
]
let features: [(package: String, name: String)] = [
    ("LoggedOut", "LoggedOut"), ("Terminal", "Terminal"), ("Archive", "Archive"),
    ("Settings", "Settings"), ("LoggedIn", "LoggedIn"),
]
func feature(_ package: String, _ product: String) -> Target.Dependency { .product(name: product, package: package) }

let package = Package(
    name: "GrepAppRoot",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "GrepAppRoot", targets: ["GrepAppRoot"])],
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../Core"),
        .package(path: "../Features/Common"),
    ] + features.map { .package(path: "../Features/\($0.package)") },
    targets: [
        .target(
            name: "GrepAppRoot",
            dependencies: [ribs, common("PresentationCommon")]
                + infrastructures.map { core("\($0)Infrastructure") }
                + areas.map { core("\($0)Domain") }
                + dataAreas.map { core("\($0)Data") }
                + features.flatMap {
                    [feature($0.package, "Feature\($0.name)Interface"), feature($0.package, "Feature\($0.name)")]
                },
            path: "Sources"
        ),
        .testTarget(
            name: "GrepAppRootTests",
            dependencies: [
                ribs, core("AuthTesting"), core("ClipboardTesting"), core("CommonDomain"), core("FileTesting"),
                core("HistoryTesting"), core("ItemDomain"), core("NetworkInfrastructure"), core("NetworkTesting"),
                core("TimeTesting"), "GrepAppRoot",
            ]
                + features.flatMap {
                    [feature($0.package, "Feature\($0.name)Interface"), feature($0.package, "Feature\($0.name)Testing")]
                },
            path: "Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
