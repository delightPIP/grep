// swift-tools-version: 6.0
import PackageDescription

// 두 화면 이상이 함께 쓰는 표시 코드(ADR-0029 결정 8). 화면이 아니라서 `Feature` 접두어를 쓰지 않는다.
//   Sources  PresentationCommon  화면 계약 JSON(ViewJSON), 보관함 행 글자(ItemRowText), Interactor 작업 띄우기(startTask)
//   Testing  PresentationCommonTesting  화면 하나를 붙여 보는 부모 Router(TestParentRouter)

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
/// Foundation 없이 JSON 글을 읽고 쓰는 `JSONValue`(ADR-0036).
let ribsChannel: Target.Dependency = .product(name: "RIBsChannel", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }

let package = Package(
    name: "PresentationCommon",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["PresentationCommon", "PresentationCommonTesting"].map { .library(name: $0, targets: [$0]) },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../Core"),
    ],
    targets: [
        .target(
            name: "PresentationCommon",
            dependencies: [
                ribs, ribsChannel, core("BundleDomain"), core("CommonDomain"), core("ConnectionDomain"), core("HandoffDomain"),
                core("ItemDomain"), core("SearchDomain"),
            ],
            path: "Sources"
        ),
        .target(name: "PresentationCommonTesting", dependencies: [ribs], path: "Testing"),
        .testTarget(
            name: "PresentationCommonTests",
            dependencies: [core("ItemDomain"), "PresentationCommon"],
            path: "Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
