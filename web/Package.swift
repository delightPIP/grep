// swift-tools-version: 6.0
import PackageDescription

// 그렙 웹 앱(Wasm) 패키지(ADR-WEB-007). JavaScriptKit 의존을 공유 코어(../core)에 넣지 않으려고 따로 둔다.
// carti-RIBs-Swift Samples/TodoModular/Web 구조를 따른다.
//   GrepWebSupport     루트 화면(채널 화면 기반 클래스는 RIBsChannel, 라이브러리 ADR-0047)
//   FeatureXxxWeb      피처의 웹 화면(뷰 계약 구현)과 뷰 팩토리. 자기 Interface만 안다
//   GrepWeb            BridgeJS가 JS로 내보내는 층(앱 채널 함수, 두더지 판단), 플랫폼 구현(fetch, JS AuthService), 앱 조립
// `@JS` 선언은 GrepWeb 한 타깃에만 둔다. 화면 상태·액션은 앱 채널 하나로 오간다(라이브러리 ADR-0037).
// 채널 코덱 `Sources/GrepWeb/Generated/BridgeCodec.swift`는 bridge-gen이 만든다(Scripts/bridge-gen.sh).
// 빌드: swift package --swift-sdk swift-6.4.2-RELEASE_wasm js (web/README.md)

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
let ribsChannel: Target.Dependency = .product(name: "RIBsChannel", package: "carti-RIBs-Swift")
let javaScriptKit: Target.Dependency = .product(name: "JavaScriptKit", package: "JavaScriptKit")
let features = ["LoggedOut", "Terminal", "Archive", "Settings"]

/// 공유 코어(`../core`)는 패키지 여러 개다(ADR-0017). 제품 이름으로 그 제품이 든 패키지를 찾는다.
let coreFeatures = ["LoggedOut", "Terminal", "Archive", "Settings", "LoggedIn", "Desktop"]
func corePackage(of product: String) -> String {
    if product == "GrepAppRoot" { return "App" }
    if product.hasPrefix("PresentationCommon") { return "Common" }
    if let feature = coreFeatures.first(where: { product.hasPrefix("Feature\($0)") }) {
        return feature
    }
    return "Core"
}
func core(_ name: String) -> Target.Dependency { .product(name: name, package: corePackage(of: name)) }

let featureTargets: [Target] = features.map { name in
    .target(
        name: "Feature\(name)Web",
        dependencies: [ribs, ribsChannel, core("Feature\(name)Interface")]
    )
}

let package = Package(
    name: "GrepWeb",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../core/Core"),
        .package(path: "../core/App"),
        .package(path: "../core/Features/Common"),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit.git", exact: "0.63.0"),
    ] + coreFeatures.map { .package(path: "../core/Features/\($0)") },
    targets: [
        .target(name: "GrepWebSupport", dependencies: [ribs, ribsChannel]),
        .executableTarget(
            name: "GrepWeb",
            dependencies: [
                ribs, ribsChannel, javaScriptKit, "GrepWebSupport",
                .product(name: "JavaScriptEventLoop", package: "JavaScriptKit"),
                core("TimeInfrastructure"), core("PresentationCommon"), core("GrepAppRoot"), core("FeatureDesktop"),
                // 채널 코덱(Generated/BridgeCodec.swift)이 상태 값 타입과 포트를 가져온다.
                core("AccountDomain"), core("AuthDomain"), core("BundleDomain"), core("CommonDomain"),
                core("ConnectionDomain"), core("HandoffDomain"), core("ItemDomain"), core("SearchDomain"),
                core("TerminalDomain"), core("AuthInfrastructure"), core("ClipboardInfrastructure"),
                core("FileInfrastructure"), core("HistoryInfrastructure"), core("ItemInfrastructure"),
                core("NetworkInfrastructure"),
            ] + features.flatMap { name -> [Target.Dependency] in
                [.target(name: "Feature\(name)Web"), core("Feature\(name)Interface")]
            },
            swiftSettings: [.enableExperimentalFeature("Extern")],
            plugins: [.plugin(name: "BridgeJS", package: "JavaScriptKit")]
        ),
    ] + featureTargets,
    swiftLanguageModes: [.v6]
)
