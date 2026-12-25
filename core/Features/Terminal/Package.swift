// swift-tools-version: 6.0
import PackageDescription

// 터미널 화면 피처(commands 2절, ADR-0015, ADR-0017). MusicSearch `Features/<피처>`와 같은 배치.
// 명령 해석기와 명령 값은 core `Terminal` 영역(TerminalDomain)에 있다(ADR-0029).
//   Interface           FeatureTerminalInterface  화면 계약(TerminalViewState·TerminalViewAction)
//   TerminalCommandKit  명령 모듈 계약(TerminalContext·TerminalCommand)과 공통 부모, 그 가짜
//   Terminal<명령>      TerminalSave·TerminalBrowse·TerminalHandoff·TerminalCollections·TerminalConnections 명령 모듈
//   TerminalMain        FeatureTerminal(RIB) · FeatureTerminalTesting(가짜) · 테스트

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }
func common(_ name: String) -> Target.Dependency { .product(name: name, package: "Common") }

let package = Package(
    name: "FeatureTerminal",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["FeatureTerminalInterface", "FeatureTerminal", "FeatureTerminalTesting"].map {
        .library(name: $0, targets: [$0])
    },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../Core"),
        .package(path: "../Common"),
    ],
    targets: [
        .target(
            name: "TerminalCommandKit",
            dependencies: [
                core("AuthInfrastructure"), core("BundleDomain"), core("ClipboardInfrastructure"),
                core("ConnectionDomain"), core("FileInfrastructure"), core("HandoffDomain"), core("ItemDomain"),
                core("SearchDomain"), core("TimeInfrastructure"), "FeatureTerminalInterface",
            ],
            path: "TerminalCommandKit/Sources"
        ),
        .target(
            name: "TerminalBrowse",
            dependencies: [
                core("ItemDomain"), core("SearchDomain"), core("TerminalDomain"), "FeatureTerminalInterface",
                "TerminalCommandKit",
            ],
            path: "TerminalBrowse/Sources"
        ),
        .target(
            name: "TerminalCollections",
            dependencies: [
                core("BundleDomain"), core("ItemDomain"), core("SearchDomain"), core("TerminalDomain"),
                "FeatureTerminalInterface", "TerminalCommandKit",
            ],
            path: "TerminalCollections/Sources"
        ),
        .target(
            name: "TerminalHandoff",
            dependencies: [
                core("ClipboardInfrastructure"), core("HandoffDomain"), core("ItemDomain"), core("SearchDomain"),
                core("TerminalDomain"), "FeatureTerminalInterface", "TerminalCommandKit",
            ],
            path: "TerminalHandoff/Sources"
        ),
        .target(
            name: "TerminalSave",
            dependencies: [
                core("CommonDomain"), core("FileInfrastructure"), core("ItemDomain"), core("SearchDomain"),
                core("TerminalDomain"), "FeatureTerminalInterface", "TerminalCommandKit",
            ],
            path: "TerminalSave/Sources"
        ),
        .target(
            name: "TerminalConnections",
            dependencies: [
                core("ConnectionDomain"), core("TerminalDomain"), "FeatureTerminalInterface", "TerminalCommandKit",
            ],
            path: "TerminalConnections/Sources"
        ),
        .target(
            name: "TerminalCommandKitTesting",
            dependencies: [
                core("AuthInfrastructure"), core("AuthTesting"), core("BundleDomain"), core("BundleTesting"),
                core("ClipboardInfrastructure"), core("ClipboardTesting"), core("ConnectionDomain"),
                core("ConnectionTesting"), core("FileInfrastructure"), core("FileTesting"), core("HandoffDomain"),
                core("HandoffTesting"), core("ItemDomain"), core("ItemTesting"), core("SearchDomain"),
                core("SearchTesting"), core("TimeInfrastructure"), core("TimeTesting"), "FeatureTerminalInterface",
                "TerminalCommandKit",
            ],
            path: "TerminalCommandKit/Testing"
        ),
        .testTarget(
            name: "TerminalSaveTests",
            dependencies: [core("ItemDomain"), core("TimeTesting"), "TerminalCommandKitTesting", "TerminalSave"],
            path: "TerminalSave/Tests"
        ),
        .testTarget(
            name: "TerminalBrowseTests",
            dependencies: [
                core("ItemDomain"), core("SearchDomain"), core("TimeTesting"), "TerminalBrowse", "TerminalCommandKit",
                "TerminalCommandKitTesting",
            ],
            path: "TerminalBrowse/Tests"
        ),
        .testTarget(
            name: "TerminalHandoffTests",
            dependencies: [
                core("ItemDomain"), core("TerminalDomain"), "FeatureTerminalInterface", "TerminalCommandKitTesting",
                "TerminalHandoff",
            ],
            path: "TerminalHandoff/Tests"
        ),
        .testTarget(
            name: "TerminalCollectionsTests",
            dependencies: [
                core("BundleDomain"), core("ItemDomain"), core("TimeTesting"), "TerminalCollections",
                "TerminalCommandKitTesting",
            ],
            path: "TerminalCollections/Tests"
        ),
        .testTarget(
            name: "TerminalConnectionsTests",
            dependencies: [
                core("ConnectionDomain"), core("TimeTesting"), "TerminalCommandKitTesting", "TerminalConnections",
            ],
            path: "TerminalConnections/Tests"
        ),
        .target(
            name: "FeatureTerminalInterface",
            dependencies: [
                ribs, core("AuthInfrastructure"), core("BundleDomain"), core("ClipboardInfrastructure"),
                core("CommonDomain"), core("ConnectionDomain"), core("FileInfrastructure"), core("HandoffDomain"),
                core("HistoryInfrastructure"), core("ItemDomain"), core("ItemInfrastructure"),
                core("NetworkInfrastructure"), core("SearchDomain"), core("TerminalDomain"), core("TimeInfrastructure"),
                common("PresentationCommon"),
            ],
            path: "Interface"
        ),
        .target(
            name: "FeatureTerminal",
            dependencies: [
                ribs, core("AuthDomain"), core("AuthInfrastructure"), core("BundleDomain"),
                core("ClipboardInfrastructure"), core("CommonDomain"), core("ConnectionDomain"),
                core("FileInfrastructure"), core("HandoffDomain"), core("HistoryInfrastructure"), core("ItemDomain"),
                core("ItemInfrastructure"), core("NetworkInfrastructure"), core("SearchDomain"), core("TerminalDomain"),
                core("TimeInfrastructure"), common("PresentationCommon"), "FeatureTerminalInterface", "TerminalBrowse",
                "TerminalCollections", "TerminalCommandKit", "TerminalConnections", "TerminalHandoff", "TerminalSave",
            ],
            path: "TerminalMain/Sources"
        ),
        .target(
            name: "FeatureTerminalTesting",
            dependencies: [ribs, "FeatureTerminalInterface"],
            path: "TerminalMain/Testing"
        ),
        .testTarget(
            name: "FeatureTerminalTests",
            dependencies: [
                ribs, core("AuthInfrastructure"), core("AuthTesting"), core("BundleData"), core("BundleDomain"),
                core("ClipboardInfrastructure"), core("ClipboardTesting"), core("CommonDomain"), core("ConnectionData"),
                core("ConnectionDomain"), core("FileInfrastructure"), core("FileTesting"), core("HandoffData"),
                core("HandoffDomain"), core("HistoryInfrastructure"), core("HistoryTesting"), core("ItemData"),
                core("ItemDomain"), core("ItemInfrastructure"), core("ItemTesting"), core("NetworkInfrastructure"),
                core("NetworkTesting"), core("SearchData"), core("SearchDomain"), core("TerminalDomain"),
                core("TimeInfrastructure"), core("TimeTesting"), common("PresentationCommon"),
                common("PresentationCommonTesting"), "FeatureTerminal", "FeatureTerminalInterface",
                "FeatureTerminalTesting",
            ],
            path: "TerminalMain/Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
