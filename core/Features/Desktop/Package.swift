// swift-tools-version: 6.0
import PackageDescription

// 데스크톱 두더지 피처(#316, ADR-0020). 두더지 카드·복사한 링크 판단·놓기 결과 요약을 한 벌로 둔다.
//   Sources  FeatureDesktop  두더지 상태와 소식 처리, 두더지 세션(플랫폼·통신·RIBs를 모른다)
// OS 일(항상 위 창, 단축키, 트레이, 클릭 통과, 자리 기억)은 플랫폼 어댑터가 맡는다.

func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }
func common(_ name: String) -> Target.Dependency { .product(name: name, package: "Common") }

let package = Package(
    name: "FeatureDesktop",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "FeatureDesktop", targets: ["FeatureDesktop"])],
    dependencies: [
        .package(path: "../../Core"),
        .package(path: "../Common"),
    ],
    targets: [
        .target(
            name: "FeatureDesktop",
            dependencies: [core("ItemDomain"), common("PresentationCommon")],
            path: "Sources"
        ),
        .testTarget(
            name: "FeatureDesktopTests",
            dependencies: [core("ItemDomain"), common("PresentationCommon"), "FeatureDesktop"],
            path: "Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
