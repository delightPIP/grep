// swift-tools-version: 6.0
import PackageDescription

// 보관함 탭 피처(#168, ARC-007). 값·Repository는 core `Search` 영역(SearchDomain·SearchData·SearchTesting)에 있다(ADR-0029).
//   Interface    FeatureArchiveInterface(화면 계약)
//   ArchiveMain  FeatureArchive(RIB) · FeatureArchiveTesting(가짜) · 테스트

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }
func common(_ name: String) -> Target.Dependency { .product(name: name, package: "Common") }

let package = Package(
    name: "FeatureArchive",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["FeatureArchiveInterface", "FeatureArchive", "FeatureArchiveTesting"].map {
        .library(name: $0, targets: [$0])
    },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../Core"),
        .package(path: "../Common"),
    ],
    targets: [
        .target(
            name: "FeatureArchiveInterface",
            dependencies: [
                ribs, core("BundleDomain"), core("ItemDomain"), core("SearchDomain"), common("PresentationCommon"),
            ],
            path: "Interface"
        ),
        .target(
            name: "FeatureArchive",
            dependencies: [
                ribs, core("BundleDomain"), core("CommonDomain"), core("ItemDomain"), core("SearchDomain"),
                common("PresentationCommon"), "FeatureArchiveInterface",
            ],
            path: "ArchiveMain/Sources"
        ),
        .target(
            name: "FeatureArchiveTesting",
            dependencies: [ribs, "FeatureArchiveInterface"],
            path: "ArchiveMain/Testing"
        ),
        .testTarget(
            name: "FeatureArchiveTests",
            dependencies: [
                ribs, core("AuthTesting"), core("BundleDomain"), core("ItemDomain"), core("NetworkInfrastructure"),
                core("NetworkTesting"), core("SearchData"), core("SearchDomain"), core("SearchTesting"),
                core("TimeInfrastructure"), core("TimeTesting"), common("PresentationCommonTesting"), "FeatureArchive",
                "FeatureArchiveInterface", "FeatureArchiveTesting",
            ],
            path: "ArchiveMain/Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
