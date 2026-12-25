// swift-tools-version: 6.0
import PackageDescription

// 터미널 화면 피처(commands 2절, ADR-0015, ADR-0017). MusicSearch `Features/<피처>`와 같은 배치.
//   Shared/Domain      TerminalDomain      줄·상태 값, 명령 해석기
//   Shared/CommandKit  TerminalCommandKit  명령 모듈 계약(TerminalContext·TerminalCommand)과 공통 부모
//   Terminal<명령>     TerminalSave·TerminalBrowse·TerminalHandoff·TerminalCollections·TerminalConnections 명령 모듈
//   TerminalMain       FeatureTerminalInterface(화면 계약) · FeatureTerminal(RIB) · FeatureTerminalTesting(가짜) · 테스트

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }

let package = Package(
    name: "FeatureTerminal",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["TerminalDomain", "FeatureTerminalInterface", "FeatureTerminal", "FeatureTerminalTesting"].map {
        .library(name: $0, targets: [$0])
    },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../Core"),
    ],
    targets: [
        .target(name: "TerminalDomain", dependencies: [core("GrepDomain")], path: "Shared/Domain/Sources"),
        .testTarget(
            name: "TerminalDomainTests",
            dependencies: ["TerminalDomain", core("GrepDomain")],
            path: "Shared/Domain/Tests"
        ),
        .target(
            name: "TerminalCommandKit",
            dependencies: [core("GrepCore"), core("ConnectionDomain"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("BundleDomain"), "TerminalDomain"],
            path: "Shared/CommandKit/Sources"
        ),
        .target(
            name: "TerminalBrowse",
            dependencies: [core("GrepCore"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), "TerminalDomain", "TerminalCommandKit"],
            path: "TerminalBrowse/Sources"
        ),
        .target(
            name: "TerminalCollections",
            dependencies: [
                core("GrepCore"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("BundleDomain"),
                "TerminalDomain", "TerminalCommandKit",
            ],
            path: "TerminalCollections/Sources"
        ),
        .target(
            name: "TerminalHandoff",
            dependencies: [core("GrepCore"), core("HandoffDomain"), core("SearchDomain"), "TerminalDomain", "TerminalCommandKit"],
            path: "TerminalHandoff/Sources"
        ),
        .target(
            name: "TerminalSave",
            dependencies: [core("GrepCore"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), "TerminalDomain", "TerminalCommandKit"],
            path: "TerminalSave/Sources"
        ),
        .target(
            name: "TerminalConnections",
            dependencies: [core("GrepCore"), core("ConnectionDomain"), "TerminalDomain", "TerminalCommandKit"],
            path: "TerminalConnections/Sources"
        ),
        .target(
            name: "TerminalCommandKitTesting",
            dependencies: [
                core("GrepCore"), core("GrepCoreTesting"), core("ConnectionDomain"), core("ConnectionTesting"),
                core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("ItemTesting"), core("HandoffTesting"), core("SearchTesting"), core("BundleDomain"), core("BundleTesting"),
                "TerminalDomain", "TerminalCommandKit",
            ],
            path: "Shared/CommandKit/Testing"
        ),
        .testTarget(
            name: "TerminalSaveTests",
            dependencies: [
                "TerminalSave", "TerminalDomain", "TerminalCommandKit", "TerminalCommandKitTesting",
                core("GrepCore"), core("GrepCoreTesting"), core("ItemDomain"), core("HandoffDomain"),
            ],
            path: "TerminalSave/Tests"
        ),
        .testTarget(
            name: "TerminalBrowseTests",
            dependencies: [
                "TerminalBrowse", "TerminalDomain", "TerminalCommandKit", "TerminalCommandKitTesting", core("SearchDomain"), core("ItemDomain"), core("HandoffDomain"),
                core("GrepCore"), core("GrepCoreTesting"),
            ],
            path: "TerminalBrowse/Tests"
        ),
        .testTarget(
            name: "TerminalHandoffTests",
            dependencies: [
                "TerminalHandoff", "TerminalDomain", "TerminalCommandKit", "TerminalCommandKitTesting",
                core("GrepCore"), core("GrepCoreTesting"),
            ],
            path: "TerminalHandoff/Tests"
        ),
        .testTarget(
            name: "TerminalCollectionsTests",
            dependencies: [
                "TerminalCollections", core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("BundleDomain"), "TerminalDomain", "TerminalCommandKit", "TerminalCommandKitTesting",
                core("GrepCore"), core("GrepCoreTesting"),
            ],
            path: "TerminalCollections/Tests"
        ),
        .testTarget(
            name: "TerminalConnectionsTests",
            dependencies: [
                "TerminalConnections", "TerminalDomain", "TerminalCommandKit", "TerminalCommandKitTesting", core("ConnectionDomain"),
                core("GrepCore"), core("GrepCoreTesting"),
            ],
            path: "TerminalConnections/Tests"
        ),
        .target(
            name: "FeatureTerminalInterface",
            dependencies: [ribs, core("GrepCore"), core("ConnectionDomain"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("BundleDomain"), "TerminalDomain"],
            path: "Interface"
        ),
        .target(
            name: "FeatureTerminal",
            dependencies: [
                ribs, core("GrepCore"), core("ConnectionDomain"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("BundleDomain"),
                "TerminalDomain", "TerminalCommandKit", "FeatureTerminalInterface",
                "TerminalBrowse", "TerminalCollections", "TerminalConnections", "TerminalHandoff", "TerminalSave",
            ],
            path: "TerminalMain/Sources"
        ),
        .target(
            name: "FeatureTerminalTesting",
            dependencies: [ribs, core("GrepCore"), core("GrepCoreTesting"), "TerminalDomain", "FeatureTerminalInterface"],
            path: "TerminalMain/Testing"
        ),
        .testTarget(
            name: "FeatureTerminalTests",
            dependencies: [
                ribs, core("GrepCore"), core("GrepCoreTesting"), core("GrepData"),
                core("ConnectionDomain"), core("ConnectionData"), core("ItemDomain"), core("HandoffDomain"), core("SearchDomain"), core("ItemData"), core("HandoffData"), core("SearchData"),
                core("BundleDomain"), core("BundleData"),
                "TerminalDomain", "FeatureTerminalInterface", "FeatureTerminal", "FeatureTerminalTesting",
            ],
            path: "TerminalMain/Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
