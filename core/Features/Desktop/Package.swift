// swift-tools-version: 6.0
import PackageDescription

// 데스크톱 두더지 피처(#316, ADR-0020). 두더지 카드·복사한 링크 판단·놓기 결과 요약을 한 벌로 둔다.
//   Shared/Domain  DesktopDomain  두더지 상태와 소식 처리(순수 로직, 플랫폼·RIBs를 모른다)
// OS 일(항상 위 창, 단축키, 트레이, 클릭 통과, 자리 기억)은 플랫폼 어댑터가 맡는다.

func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }

let package = Package(
    name: "FeatureDesktop",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["DesktopDomain"].map { .library(name: $0, targets: [$0]) },
    dependencies: [
        .package(path: "../../Core"),
    ],
    targets: [
        .target(name: "DesktopDomain", dependencies: [core("GrepDomain")], path: "Shared/Domain/Sources"),
        .testTarget(name: "DesktopDomainTests", dependencies: ["DesktopDomain", core("GrepDomain")], path: "Shared/Domain/Tests"),
    ],
    swiftLanguageModes: [.v6]
)
