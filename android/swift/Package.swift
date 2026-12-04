// swift-tools-version: 6.1
import PackageDescription

// 그렙 Android 앱에 넣을 Swift 라이브러리(libGrepBridge.so) 하나(ADR-0015).
// swift-java의 SwiftJava는 동적 라이브러리 전용이라 피처별 Android 화면 모듈은 SwiftPM 타깃으로 나누고 한 .so로 링크한다.
//   GrepAndroidSupport       루트 화면(채널 화면 기반 클래스는 RIBsChannel, 라이브러리 ADR-0047)
//   FeatureXxxAndroid        피처의 Android 화면(뷰 계약 구현)과 뷰 팩토리. 자기 Interface만 안다
//   GrepAndroid              전체 앱과 피처별 단독 실행(demo) 조립, 플랫폼 포트 어댑터. 호스트에서 테스트한다
//   GrepBridge               JNI 진입점, 앱 채널 코덱(Generated/BridgeCodec.swift, Scripts/bridge-gen.sh),
//                            포트용 swift-java 바인딩
// 피처 화면 상태·액션은 앱 채널 하나로 오간다(라이브러리 ADR-0037).
// 빌드에 JAVA_HOME(JDK 21)과 `swift build --disable-sandbox`가 필요하다.

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
let ribsAndroid: Target.Dependency = .product(name: "RIBsAndroid", package: "carti-RIBs-Swift")
let ribsChannel: Target.Dependency = .product(name: "RIBsChannel", package: "carti-RIBs-Swift")
let features = ["LoggedOut", "Terminal", "Archive", "Settings"]

/// 공유 코어(`../core`)는 패키지 여러 개다(ADR-0017). 제품 이름으로 그 제품이 든 패키지를 찾는다.
let coreFeatures = ["LoggedOut", "Terminal", "Archive", "Settings", "LoggedIn"]
func corePackage(of product: String) -> String {
    if product == "GrepAppRoot" { return "App" }
    if let feature = coreFeatures.first(where: { product.hasPrefix("Feature\($0)") || product.hasPrefix($0) }) {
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
    ],
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.3.1")),
        .package(path: "../../core/Core"),
        .package(path: "../../core/App"),
        .package(url: "https://github.com/swiftlang/swift-java", exact: "0.7.0"),
    ] + coreFeatures.map { .package(path: "../../core/Features/\($0)") },
    targets: [
        .target(name: "GrepAndroidSupport", dependencies: [ribs, ribsAndroid, ribsChannel]),
        .target(
            name: "GrepAndroid",
            dependencies: [
                ribs, ribsAndroid, ribsChannel, "GrepAndroidSupport",
                core("GrepCore"), core("GrepCoreTesting"), core("GrepData"), core("GrepAppRoot"),
                core("FeatureLoggedInInterface"), core("FeatureLoggedIn"),
            ]
                + features.flatMap { name -> [Target.Dependency] in
                    [
                        .target(name: "Feature\(name)Android"),
                        core("Feature\(name)Interface"), core("Feature\(name)"), core("Feature\(name)Testing"),
                    ]
                }
        ),
        .target(
            name: "GrepBridge",
            dependencies: [
                "GrepAndroid", "GrepAndroidSupport", ribsAndroid, ribsChannel,
                core("GrepCore"), core("GrepDomain"), core("GrepAppRoot"),
                // 채널 코덱(Generated/BridgeCodec.swift)이 상태 값 타입을 가져온다.
                core("TerminalDomain"), core("ArchiveDomain"), core("SettingsDomain"),
                .product(name: "SwiftJava", package: "swift-java"),
            ] + features.flatMap { name -> [Target.Dependency] in
                [.target(name: "Feature\(name)Android"), core("Feature\(name)Interface")]
            },
            exclude: ["swift-java.config"],
            plugins: [.plugin(name: "JExtractSwiftPlugin", package: "swift-java")]
        ),
        .testTarget(
            name: "GrepAndroidTests",
            // 채널 코덱을 쓰려고 GrepBridge를 가져온다. GrepBridge가 swift-java를 쓰는 동안은 SwiftJava도 함께 둔다.
            dependencies: [
                "GrepBridge", "GrepAndroid", "GrepAndroidSupport", ribs, ribsChannel, core("GrepCore"), core("GrepCoreTesting"),
                .product(name: "SwiftJava", package: "swift-java"),
            ]
                + features.flatMap { name -> [Target.Dependency] in [.target(name: "Feature\(name)Android"), core("Feature\(name)Interface")] }
        ),
    ] + featureTargets,
    swiftLanguageModes: [.v6]
)
