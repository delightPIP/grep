// swift-tools-version: 6.1
import PackageDescription

// 그렙 Android 앱에 넣을 Swift 라이브러리(libGrepBridge.so)와, 피처 단독 실행 앱에 넣을 라이브러리(libGrepBridgeDemo.so).
// 피처별 Android 화면 모듈은 SwiftPM 타깃으로 나누고 한 .so로 링크한다(ADR-0015).
// 데모 라이브러리는 GrepBridge를 통째로 품으므로 앱 하나에는 둘 중 하나만 싣는다.
//   GrepAndroidSupport       루트 화면(채널 화면 기반 클래스는 RIBsChannel, 라이브러리 ADR-0047)
//   FeatureXxxAndroid        피처의 Android 화면(뷰 계약 구현)과 뷰 팩토리. 자기 Interface만 안다
//   GrepAndroid              전체 앱 조립, 공유 저장. 호스트에서 테스트한다
//   GrepBridge               JNI 진입점, 앱 채널 코덱·포트 프록시(Generated/BridgeCodec.swift, Scripts/bridge-gen.sh)
//   GrepBridgeDemo           피처별 단독 실행 조립과 JNI 시작점. 테스트 대역(…Testing)을 쓰는 곳은 여기뿐이다
// 피처 화면 상태·액션과 플랫폼 포트 호출은 앱 채널로 오간다(라이브러리 ADR-0037·0043, ADR-0026).

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
let ribsAndroid: Target.Dependency = .product(name: "RIBsAndroid", package: "carti-RIBs-Swift")
let ribsChannel: Target.Dependency = .product(name: "RIBsChannel", package: "carti-RIBs-Swift")
let features = ["LoggedOut", "Terminal", "Archive", "Settings"]

/// 공유 코어(`../core`)는 패키지 여러 개다(ADR-0017). 제품 이름으로 그 제품이 든 패키지를 찾는다.
let coreFeatures = ["LoggedOut", "Terminal", "Archive", "Settings", "LoggedIn"]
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
        name: "Feature\(name)Android",
        dependencies: [ribs, ribsChannel, core("Feature\(name)Interface")]
    )
}

let package = Package(
    name: "GrepAndroidSwift",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "GrepBridge", type: .dynamic, targets: ["GrepBridge"]),
        .library(name: "GrepBridgeDemo", type: .dynamic, targets: ["GrepBridgeDemo"]),
    ],
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../core/Core"),
        .package(path: "../../core/App"),
        .package(path: "../../core/Features/Common"),
    ] + coreFeatures.map { .package(path: "../../core/Features/\($0)") },
    targets: [
        .target(name: "GrepAndroidSupport", dependencies: [ribs, ribsAndroid, ribsChannel]),
        .target(
            name: "GrepAndroid",
            dependencies: [
                ribs, ribsAndroid, ribsChannel, "GrepAndroidSupport",
                core("AuthInfrastructure"), core("FileInfrastructure"), core("ItemDomain"), core("GrepAppRoot"),
            ]
                + features.flatMap { name -> [Target.Dependency] in
                    [.target(name: "Feature\(name)Android"), core("Feature\(name)Interface")]
                }
        ),
        .target(
            name: "GrepBridge",
            dependencies: [
                "GrepAndroid", "GrepAndroidSupport", ribsAndroid, ribsChannel,
                core("PresentationCommon"), core("GrepAppRoot"),
                // 채널 코덱(Generated/BridgeCodec.swift)이 상태 값 타입과 포트를 가져온다.
                core("AccountDomain"), core("AuthDomain"), core("BundleDomain"), core("CommonDomain"),
                core("ConnectionDomain"), core("HandoffDomain"), core("ItemDomain"), core("SearchDomain"),
                core("TerminalDomain"), core("AuthInfrastructure"), core("ClipboardInfrastructure"),
                core("FileInfrastructure"), core("HistoryInfrastructure"), core("ItemInfrastructure"),
                core("NetworkInfrastructure"), core("TimeInfrastructure"),
            ] + features.flatMap { name -> [Target.Dependency] in
                [.target(name: "Feature\(name)Android"), core("Feature\(name)Interface")]
            }
        ),
        .target(
            name: "GrepBridgeDemo",
            dependencies: [
                "GrepBridge", "GrepAndroid", "GrepAndroidSupport", ribs, ribsAndroid,
                core("AuthDomain"), core("AuthInfrastructure"), core("AuthTesting"), core("BundleDomain"),
                core("ConnectionDomain"), core("HandoffDomain"), core("ItemDomain"), core("SearchDomain"),
                core("PresentationCommonTesting"),
                "FeatureLoggedOutAndroid", core("FeatureLoggedOutInterface"), core("FeatureLoggedOut"),
                "FeatureTerminalAndroid", core("FeatureTerminalInterface"),
            ]
        ),
        .testTarget(
            name: "GrepAndroidTests",
            // 채널 코덱·포트 프록시를 쓰려고 GrepBridge를 가져온다.
            dependencies: [
                "GrepBridge", "GrepBridgeDemo", "GrepAndroid", "GrepAndroidSupport", ribs, ribsChannel,
                core("AuthTesting"), core("BundleDomain"), core("ClipboardTesting"), core("ConnectionDomain"),
                core("FileTesting"), core("HistoryTesting"), core("ItemData"), core("ItemDomain"),
                core("NetworkTesting"), core("SearchDomain"), core("TimeTesting"), core("PresentationCommon"),
                core("GrepAppRoot"),
            ]
                + features.flatMap { name -> [Target.Dependency] in [.target(name: "Feature\(name)Android"), core("Feature\(name)Interface")] }
        ),
    ] + featureTargets,
    swiftLanguageModes: [.v6]
)
