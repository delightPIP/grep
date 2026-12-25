import ProjectDescription

// 그렙 맥 앱(ADR-0021). 생성: `mac/`에서 `tuist generate --no-open`.
//   GrepMacPlatform  OS 어댑터(자리 계산, 설정, 놓기 저장, 단축키, 메뉴 막대, 클립보드)
//   FeatureMacMole   두더지 창(판단은 core FeatureDesktop의 MoleLogic)
//   GrepMac          메뉴 막대 앱. 빠른 창은 ../ios의 화면·어댑터·플랫폼 모듈을 macOS로 빌드해 쓴다

let deploymentTargets: DeploymentTargets = .macOS("14.0")
let swiftSettings: Settings = .settings(base: ["SWIFT_VERSION": "6.0"])
let bundlePrefix = "com.unwrap.grep.mac"
/// ios/Project.swift `apiBaseURL`과 같은 서버.
let apiBaseURL = "https://grep-l7kv.onrender.com"
/// 앱 버전. 릴리스 태그 `mac-v<버전>`과 같아야 한다(mac-dmg 워크플로가 확인한다). 올릴 때마다 빌드 번호도 1 올린다.
let appVersion = "0.1.2"
let buildNumber = "3"

func ios(_ target: String) -> TargetDependency { .project(target: target, path: "../ios") }

let platformTarget: Target = .target(
    name: "GrepMacPlatform",
    destinations: .macOS,
    product: .staticFramework,
    bundleId: "\(bundlePrefix).platform",
    deploymentTargets: deploymentTargets,
    sources: ["Platform/Sources/**"],
    dependencies: [
        ios("GrepPlatform"),
        .package(product: "ItemDomain"),
        .package(product: "TimeInfrastructure"),
        .package(product: "FeatureDesktop"),
    ],
    settings: swiftSettings
)

let platformTestsTarget: Target = .target(
    name: "GrepMacPlatformTests",
    destinations: .macOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).platform.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Platform/Tests/**"],
    dependencies: [
        .target(name: "GrepMacPlatform"),
        ios("GrepPlatform"),
        .package(product: "GrepCoreTesting"),
        .package(product: "ItemData"),
        .package(product: "NetworkInfrastructure"),
        .package(product: "FeatureDesktop"),
    ],
    settings: swiftSettings
)

let moleTarget: Target = .target(
    name: "FeatureMacMole",
    destinations: .macOS,
    product: .staticFramework,
    bundleId: "\(bundlePrefix).mole",
    deploymentTargets: deploymentTargets,
    sources: ["Mole/Sources/**"],
    dependencies: [
        .target(name: "GrepMacPlatform"),
        ios("FeatureTerminalUI"),
        .package(product: "TimeInfrastructure"),
        .package(product: "FeatureDesktop"),
    ],
    settings: swiftSettings
)

let moleTestsTarget: Target = .target(
    name: "FeatureMacMoleTests",
    destinations: .macOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).mole.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Mole/Tests/**"],
    dependencies: [
        .target(name: "FeatureMacMole"),
        .package(product: "GrepCoreTesting"),
        .package(product: "FeatureDesktop"),
    ],
    settings: swiftSettings
)

let appTarget: Target = .target(
    name: "GrepMac",
    destinations: .macOS,
    product: .app,
    bundleId: bundlePrefix,
    deploymentTargets: deploymentTargets,
    infoPlist: .extendingDefault(with: [
        "CFBundleDisplayName": "그렙",
        "CFBundleShortVersionString": "$(MARKETING_VERSION)",
        "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
        // 메뉴 막대 앱: 독 아이콘과 앱 메뉴를 띄우지 않는다.
        "LSUIElement": true,
        "SUPABASE_URL": "$(SUPABASE_URL)",
        "SUPABASE_PUBLISHABLE_KEY": "$(SUPABASE_PUBLISHABLE_KEY)",
        "GREP_API_BASE_URL": .string(apiBaseURL),
    ]),
    sources: ["App/Sources/**"],
    // 앱 아이콘(두더지). 그림은 `python Scripts/make-app-icons.py`로 만든다.
    resources: ["App/Resources/**"],
    dependencies: [
        .target(name: "GrepMacPlatform"),
        .target(name: "FeatureMacMole"),
        ios("GrepPlatform"),
        ios("FeatureLoggedOutAdapter"),
        ios("FeatureTerminalAdapter"),
        ios("FeatureLoggedInAdapter"),
        ios("FeatureLoggedInUI"),
        .package(product: "RIBs"),
        .package(product: "RIBsSwiftUI"),
        .package(product: "AuthInfrastructure"),
        .package(product: "ItemDomain"),
        .package(product: "GrepAppRoot"),
        .package(product: "FeatureDesktop"),
        .package(product: "FeatureArchiveInterface"),
        .package(product: "FeatureSettingsInterface"),
        .package(product: "FeatureLoggedOutInterface"),
        .package(product: "FeatureTerminalInterface"),
    ],
    settings: .settings(
        base: [
            "SWIFT_VERSION": "6.0",
            "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
            "MARKETING_VERSION": .string(appVersion),
            "CURRENT_PROJECT_VERSION": .string(buildNumber),
        ],
        configurations: [
            .debug(name: .debug, xcconfig: "Config/App.xcconfig"),
            .release(name: .release, xcconfig: "Config/App.xcconfig"),
        ]
    )
)

let project = Project(
    name: "GrepMac",
    packages: [
        .local(path: "../core/Core"),
        .local(path: "../core/Features/Common"),
        .local(path: "../core/Features/LoggedOut"),
        .local(path: "../core/Features/Terminal"),
        .local(path: "../core/Features/Archive"),
        .local(path: "../core/Features/Settings"),
        .local(path: "../core/Features/LoggedIn"),
        .local(path: "../core/Features/Desktop"),
        .local(path: "../core/App"),
        .remote(url: "https://github.com/carti1108/carti-RIBs-Swift.git", requirement: .upToNextMinor(from: "0.4.0")),
    ],
    targets: [platformTarget, platformTestsTarget, moleTarget, moleTestsTarget, appTarget]
)
