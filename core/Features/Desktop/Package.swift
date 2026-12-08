// swift-tools-version: 6.0
import PackageDescription

// 데스크톱 두더지 피처(#316, ADR-0020). 두더지 카드·복사한 링크 판단·놓기 결과 요약을 한 벌로 둔다.
//   Sources  FeatureDesktop  두더지 상태와 소식 처리, 두더지 세션(플랫폼·RIBs를 모른다)
// 링크 확인 계약과 구현(`GET /items/lookup`, #336)은 core `Item` 영역(ItemDomain·ItemData)에 있다(ADR-0029).
// OS 일(항상 위 창, 단축키, 트레이, 클릭 통과, 자리 기억)은 플랫폼 어댑터가 맡는다.

func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }

let package = Package(
    name: "FeatureDesktop",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "FeatureDesktop", targets: ["FeatureDesktop"])],
    dependencies: [
        .package(path: "../../Core"),
    ],
    targets: [
        .target(name: "FeatureDesktop", dependencies: [core("GrepDomain"), core("ItemDomain")], path: "Sources"),
        .testTarget(name: "FeatureDesktopTests", dependencies: ["FeatureDesktop", core("GrepDomain")], path: "Tests"),
    ],
    swiftLanguageModes: [.v6]
)
