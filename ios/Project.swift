import ProjectDescription

// 그렙 iOS 앱(ADR-0015). 생성: `ios/`에서 `tuist generate --no-open`.
// 피처 로직은 공유 SwiftPM 패키지들(../core/Core·Features/*·App)에 있고, 여기에는 플랫폼 포트와 SwiftUI 화면만 둔다.
//   GrepPlatform       HTTPTransport·AuthService·ClipboardPort·FilePort·HistoryStore iOS 구현
//   FeatureXxxUI       순수 SwiftUI 뷰. 값과 콜백만 받는다. SwiftUI에만 의존한다
//   FeatureXxxAdapter  코어 ViewContract 구현과 XxxScreenFactory
//   FeatureXxxExample  피처 하나만 띄우는 Example 앱
//   Grep               GrepAppRoot와 어댑터·플랫폼 포트를 잇는 앱

let deploymentTargets: DeploymentTargets = .iOS("17.0")
/// 맥 앱(ADR-0021)도 함께 쓰는 화면·어댑터·플랫폼 모듈. 맥 앱은 `../mac`에서 이 대상들을 가져간다.
let sharedDestinations: Destinations = [.iPhone, .iPad, .mac]
let sharedDeploymentTargets: DeploymentTargets = .multiplatform(iOS: "17.0", macOS: "14.0")
let swiftSettings: Settings = .settings(base: ["SWIFT_VERSION": "6.0"])
let bundlePrefix = "com.unwrap.grep"
/// 앱과 공유 확장이 붙는 서버(Render 배포 서버). 로컬 서버로 확인할 때는 UserDefaults `grepBaseURL`로 바꾼다.
let apiBaseURL = "https://grep-l7kv.onrender.com"
let features = ["LoggedOut", "Terminal"]

func uiTarget(_ name: String) -> Target {
    .target(
        name: "Feature\(name)UI",
        destinations: sharedDestinations,
        product: .staticFramework,
        bundleId: "\(bundlePrefix).feature.\(name.lowercased()).ui",
        deploymentTargets: sharedDeploymentTargets,
        sources: ["Features/\(name)/UI/**"],
        settings: swiftSettings
    )
}

/// 피처 어댑터가 값을 그리려고 가져오는 영역 모듈(ADR-0029).
let adapterExtraDependencies: [String: [TargetDependency]] = [
    "LoggedOut": [
        .package(product: "AuthDomain"),
    ],
    "Terminal": [
        .package(product: "BundleDomain"), .package(product: "CommonDomain"),
        .package(product: "ConnectionDomain"), .package(product: "ItemDomain"),
        .package(product: "SearchDomain"),
    ],
]

func adapterTarget(_ name: String, extraDependencies: [TargetDependency] = []) -> Target {
    .target(
        name: "Feature\(name)Adapter",
        destinations: sharedDestinations,
        product: .staticFramework,
        bundleId: "\(bundlePrefix).feature.\(name.lowercased()).adapter",
        deploymentTargets: sharedDeploymentTargets,
        sources: ["Features/\(name)/Adapter/**"],
        dependencies: [
            .target(name: "Feature\(name)UI"),
            .package(product: "RIBs"),
            .package(product: "RIBsSwiftUI"),
            .package(product: "Feature\(name)Interface"),
        ] + extraDependencies,
        settings: swiftSettings
    )
}

/// 피처 Example이 쓰는 영역 모듈과 대역. Repository 대역을 꽂는다(ADR-0029).
let exampleExtraDependencies: [String: [TargetDependency]] = [
    "LoggedOut": [
        .package(product: "AuthDomain"), .package(product: "AuthInfrastructure"),
        .package(product: "AuthTesting"), .package(product: "PresentationCommonTesting"),
    ],
    "Terminal": [
        .package(product: "AuthInfrastructure"), .package(product: "AuthTesting"),
        .package(product: "BundleDomain"), .package(product: "BundleTesting"),
        .package(product: "ClipboardInfrastructure"), .package(product: "ClipboardTesting"),
        .package(product: "ConnectionDomain"), .package(product: "ConnectionTesting"),
        .package(product: "FileInfrastructure"), .package(product: "FileTesting"),
        .package(product: "HandoffDomain"), .package(product: "HandoffTesting"),
        .package(product: "HistoryInfrastructure"), .package(product: "HistoryTesting"),
        .package(product: "ItemDomain"), .package(product: "ItemTesting"),
        .package(product: "NetworkInfrastructure"), .package(product: "PresentationCommonTesting"),
        .package(product: "SearchDomain"), .package(product: "SearchTesting"),
        .package(product: "TimeInfrastructure"), .package(product: "TimeTesting"),
    ],
]

func exampleTarget(_ name: String, extraDependencies: [TargetDependency] = []) -> Target {
    .target(
        name: "Feature\(name)Example",
        destinations: .iOS,
        product: .app,
        bundleId: "\(bundlePrefix).feature.\(name.lowercased()).example",
        deploymentTargets: deploymentTargets,
        infoPlist: .extendingDefault(with: ["UILaunchScreen": [:]]),
        sources: ["Features/\(name)/Example/**"],
        dependencies: [
            .target(name: "Feature\(name)Adapter"),
            .package(product: "RIBs"),
            .package(product: "RIBsSwiftUI"),
            .package(product: "Feature\(name)Interface"),
            .package(product: "Feature\(name)"),
            .package(product: "Feature\(name)Testing"),
        ] + extraDependencies,
        settings: swiftSettings
    )
}

let platformTarget: Target = .target(
    name: "GrepPlatform",
    destinations: sharedDestinations,
    product: .staticFramework,
    bundleId: "\(bundlePrefix).platform",
    deploymentTargets: sharedDeploymentTargets,
    sources: ["Platform/Sources/**"],
    dependencies: [
        .package(product: "AuthDomain"),
        .package(product: "AuthInfrastructure"),
        .package(product: "ClipboardInfrastructure"),
        .package(product: "FileInfrastructure"),
        .package(product: "HistoryInfrastructure"),
        .package(product: "ItemDomain"),
        .package(product: "ItemInfrastructure"),
        .package(product: "NetworkInfrastructure"),
        .package(product: "PresentationCommon"),
    ],
    settings: swiftSettings
)

let platformTestsTarget: Target = .target(
    name: "GrepPlatformTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).platform.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Platform/Tests/**"],
    dependencies: [
        .target(name: "GrepPlatform"),
        .package(product: "AuthDomain"),
        .package(product: "AuthInfrastructure"),
        .package(product: "AuthTesting"),
        .package(product: "ClipboardInfrastructure"),
        .package(product: "FileInfrastructure"),
        .package(product: "HistoryInfrastructure"),
        .package(product: "ItemData"),
        .package(product: "ItemDomain"),
        .package(product: "NetworkInfrastructure"),
    ],
    settings: swiftSettings
)

let loggedInUITarget: Target = uiTarget("LoggedIn")

let loggedInAdapterTarget: Target = .target(
    name: "FeatureLoggedInAdapter",
    destinations: sharedDestinations,
    product: .staticFramework,
    bundleId: "\(bundlePrefix).feature.loggedin.adapter",
    deploymentTargets: sharedDeploymentTargets,
    sources: ["Features/LoggedIn/Adapter/**"],
    dependencies: [
        .target(name: "FeatureLoggedInUI"),
        .package(product: "RIBs"),
        .package(product: "AuthDomain"),
        .package(product: "AuthInfrastructure"),
        .package(product: "CommonDomain"),
        .package(product: "ConnectionDomain"),
        .package(product: "ItemDomain"),
        .package(product: "PresentationCommon"),
        .package(product: "FeatureArchiveInterface"),
        .package(product: "FeatureSettingsInterface"),
    ],
    settings: swiftSettings
)

let loggedInExampleTarget: Target = .target(
    name: "FeatureLoggedInExample",
    destinations: .iOS,
    product: .app,
    bundleId: "\(bundlePrefix).feature.loggedin.example",
    deploymentTargets: deploymentTargets,
    infoPlist: .extendingDefault(with: ["UILaunchScreen": [:]]),
    sources: ["Features/LoggedIn/Example/**"],
    dependencies: [
        .target(name: "FeatureLoggedInAdapter"),
        .target(name: "FeatureLoggedInUI"),
        .target(name: "FeatureTerminalAdapter"),
        .package(product: "RIBs"),
        .package(product: "RIBsSwiftUI"),
        .package(product: "AuthInfrastructure"),
        .package(product: "AuthTesting"),
        .package(product: "BundleDomain"),
        .package(product: "BundleTesting"),
        .package(product: "ClipboardInfrastructure"),
        .package(product: "ClipboardTesting"),
        .package(product: "ConnectionDomain"),
        .package(product: "ConnectionTesting"),
        .package(product: "FileInfrastructure"),
        .package(product: "FileTesting"),
        .package(product: "HandoffDomain"),
        .package(product: "HandoffTesting"),
        .package(product: "HistoryInfrastructure"),
        .package(product: "HistoryTesting"),
        .package(product: "ItemDomain"),
        .package(product: "ItemTesting"),
        .package(product: "NetworkInfrastructure"),
        .package(product: "PresentationCommonTesting"),
        .package(product: "SearchDomain"),
        .package(product: "SearchTesting"),
        .package(product: "TimeInfrastructure"),
        .package(product: "TimeTesting"),
        .package(product: "FeatureTerminalInterface"),
        .package(product: "FeatureTerminal"),
        .package(product: "FeatureTerminalTesting"),
        .package(product: "FeatureArchiveInterface"),
        .package(product: "FeatureSettingsInterface"),
    ],
    settings: swiftSettings
)

let loggedInAdapterTestsTarget: Target = .target(
    name: "FeatureLoggedInAdapterTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).feature.loggedin.adapter.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Features/LoggedIn/Tests/**"],
    dependencies: [
        .target(name: "FeatureLoggedInAdapter"),
        .target(name: "FeatureLoggedInUI"),
        .package(product: "BundleDomain"),
        .package(product: "ConnectionDomain"),
        .package(product: "ItemDomain"),
        .package(product: "FeatureArchiveInterface"),
        .package(product: "FeatureSettingsInterface"),
    ],
    settings: swiftSettings
)

let loggedOutAdapterTestsTarget: Target = .target(
    name: "FeatureLoggedOutAdapterTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).feature.loggedout.adapter.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Features/LoggedOut/Tests/**"],
    dependencies: [
        .target(name: "FeatureLoggedOutAdapter"),
        .target(name: "FeatureLoggedOutUI"),
        .package(product: "FeatureLoggedOutInterface"),
    ],
    settings: swiftSettings
)

let terminalAdapterTestsTarget: Target = .target(
    name: "FeatureTerminalAdapterTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).feature.terminal.adapter.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Features/Terminal/Tests/**"],
    dependencies: [
        .target(name: "FeatureTerminalAdapter"),
        .target(name: "FeatureTerminalUI"),
        .package(product: "BundleDomain"),
        .package(product: "ConnectionDomain"),
        .package(product: "HandoffDomain"),
        .package(product: "ItemDomain"),
        .package(product: "SearchDomain"),
        .package(product: "FeatureTerminalInterface"),
    ],
    settings: swiftSettings
)

// #216 공유 확장. 화면은 core를 모르는 FeatureShareUI, 저장은 GrepPlatform 대기열(#204)로만 한다.
let shareUITarget: Target = uiTarget("Share")

let shareUITestsTarget: Target = .target(
    name: "FeatureShareUITests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).feature.share.ui.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Features/Share/Tests/**"],
    dependencies: [.target(name: "FeatureShareUI")],
    settings: swiftSettings
)

/// 앱과 확장이 함께 쓰는 대기열(앱 그룹)·로그인(키체인), ADR-IOS-009.
let sharedEntitlements: Entitlements = .dictionary([
    "com.apple.security.application-groups": .array([.string("group.com.unwrap.grep")]),
    "keychain-access-groups": .array([.string("$(AppIdentifierPrefix)com.unwrap.grep.shared")]),
])

/// 공유 시트에 그렙이 보이는 조건(ADR-0031). COM-004의 파일 8종·웹 주소·글이 1~10개 있을 때만 보인다.
/// 받지 않는 첨부가 섞였으면 받는 것만 저장하고 빠진 것을 알린다(MOB-003 규칙 10).
/// 형식을 바꾸면 `Platform/Sources/ShareFileFormat.swift`도 같이 바꾼다.
let shareActivationRule: String = {
    let formats = [
        "public.png", "public.jpeg", "org.webmproject.webp", "public.heic",
        "com.adobe.pdf", "org.openxmlformats.wordprocessingml.document",
        // 글 자체와 md·txt 파일.
        "net.daringfireball.markdown", "public.plain-text",
    ].map { "ANY $a.registeredTypeIdentifiers UTI-CONFORMS-TO \"\($0)\"" }
    let others = [
        // 화면 캡처 편집처럼 형식을 밝히지 않은 이미지.
        "ANY $a.registeredTypeIdentifiers UTI-EQUALS \"public.image\"",
        // 디스크의 파일은 형식과 상관없이 `public.url`도 알리므로 파일은 뺀다.
        "(ANY $a.registeredTypeIdentifiers UTI-EQUALS \"public.url\""
            + " AND NOT (ANY $a.registeredTypeIdentifiers UTI-EQUALS \"public.file-url\"))",
    ]
    let acceptedCount = "SUBQUERY($i.attachments, $a, \((formats + others).joined(separator: " || "))).@count"
    // iOS는 `BETWEEN {1, 10}`처럼 배열이 든 식을 안전하지 않다고 보고 규칙을 늘 거짓으로 친다. 견주기 두 개로 나눈다.
    return "SUBQUERY(extensionItems, $i, \(acceptedCount) >= 1 AND \(acceptedCount) <= 10).@count >= 1"
}()

let shareExtensionTarget: Target = .target(
    name: "GrepShareExtension",
    destinations: .iOS,
    product: .appExtension,
    bundleId: "\(bundlePrefix).share",
    deploymentTargets: deploymentTargets,
    infoPlist: .extendingDefault(with: [
        "CFBundleDisplayName": "그렙",
        // #271 만료된 토큰을 확장에서 갱신한다(MOB-003 규칙 2). 값은 앱과 같은 Config/App.xcconfig에서 온다.
        "SUPABASE_URL": "$(SUPABASE_URL)",
        "SUPABASE_PUBLISHABLE_KEY": "$(SUPABASE_PUBLISHABLE_KEY)",
        "GREP_API_BASE_URL": .string(apiBaseURL),
        "GrepKeychainAccessGroup": "$(AppIdentifierPrefix)com.unwrap.grep.shared",
        "NSExtension": .dictionary([
            "NSExtensionPointIdentifier": "com.apple.share-services",
            "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).ShareViewController",
            "NSExtensionAttributes": .dictionary([
                "NSExtensionActivationRule": .string(shareActivationRule),
            ]),
        ]),
    ]),
    sources: ["ShareExtension/Sources/**"],
    entitlements: sharedEntitlements,
    dependencies: [
        .target(name: "FeatureShareUI"),
        .target(name: "GrepPlatform"),
        .package(product: "AuthDomain"),
        .package(product: "ItemDomain"),
        .package(product: "GrepAppRoot"),
    ],
    settings: .settings(
        base: ["SWIFT_VERSION": "6.0"],
        configurations: [
            .debug(name: .debug, xcconfig: "Config/App.xcconfig"),
            .release(name: .release, xcconfig: "Config/App.xcconfig"),
        ]
    )
)

let appDependencies: [TargetDependency] = features.map { .target(name: "Feature\($0)Adapter") } + [
    .target(name: "FeatureLoggedInUI"),
    .target(name: "FeatureLoggedInAdapter"),
    .target(name: "GrepPlatform"),
    .target(name: "GrepShareExtension"),
    .package(product: "RIBs"),
    .package(product: "RIBsSwiftUI"),
    .package(product: "AuthInfrastructure"),
    .package(product: "ItemDomain"),
    .package(product: "ItemInfrastructure"),
    .package(product: "GrepAppRoot"),
    .package(product: "FeatureLoggedOutInterface"),
    .package(product: "FeatureTerminalInterface"),
    .package(product: "FeatureArchiveInterface"),
    .package(product: "FeatureSettingsInterface"),
]

let appInfoPlist: InfoPlist = .extendingDefault(with: [
    "UILaunchScreen": .dictionary([:]),
    // U12-B-09: 아이폰은 세로 고정. 아이패드는 그대로 둔다.
    "UISupportedInterfaceOrientations~iphone": .array(["UIInterfaceOrientationPortrait"]),
    // ACC-001 로그인. 값은 Config/App.xcconfig → 커밋하지 않는 Secrets.xcconfig에서 온다.
    "SUPABASE_URL": "$(SUPABASE_URL)",
    "SUPABASE_PUBLISHABLE_KEY": "$(SUPABASE_PUBLISHABLE_KEY)",
    "GREP_API_BASE_URL": .string(apiBaseURL),
    // #204 공유 확장과 함께 쓰는 키체인 그룹. 서명 팀이 없으면 접두가 비어 앱만 쓴다(SharedContainer).
    "GrepKeychainAccessGroup": "$(AppIdentifierPrefix)com.unwrap.grep.shared",
    // U13-A-06 ADR-IOS-009: 공유 대기열이 남으면 연결이 돌아왔을 때 앱을 열지 않고 비운다.
    "UIBackgroundModes": .array(["fetch"]),
    "BGTaskSchedulerPermittedIdentifiers": .array(["com.unwrap.grep.share-drain"]),
    "CFBundleURLTypes": .array([
        .dictionary([
            "CFBundleURLName": .string(bundlePrefix),
            "CFBundleURLSchemes": .array([.string("grep")]),
        ]),
    ]),
])

let appTarget: Target = .target(
    name: "Grep",
    destinations: .iOS,
    product: .app,
    bundleId: bundlePrefix,
    deploymentTargets: deploymentTargets,
    infoPlist: appInfoPlist,
    sources: ["App/Sources/**"],
    // 앱 아이콘(두더지). 그림은 `python Scripts/make-app-icons.py`로 만든다.
    resources: ["App/Resources/**"],
    // #204 ADR-IOS-009: 공유 확장과 대기열(앱 그룹)·로그인(키체인)을 함께 쓴다.
    entitlements: sharedEntitlements,
    dependencies: appDependencies,
    settings: .settings(
        base: ["SWIFT_VERSION": "6.0", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon"],
        configurations: [
            .debug(name: .debug, xcconfig: "Config/App.xcconfig"),
            .release(name: .release, xcconfig: "Config/App.xcconfig"),
        ]
    )
)

let allTargets: [Target] =
    features.map(uiTarget)
    + features.map { adapterTarget($0, extraDependencies: adapterExtraDependencies[$0] ?? []) }
    + features.map { exampleTarget($0, extraDependencies: exampleExtraDependencies[$0] ?? []) }
    + [
        loggedInUITarget,
        loggedInAdapterTarget,
        loggedInExampleTarget,
        loggedInAdapterTestsTarget,
        loggedOutAdapterTestsTarget,
        terminalAdapterTestsTarget,
        platformTarget,
        platformTestsTarget,
        shareUITarget,
        shareUITestsTarget,
        shareExtensionTarget,
        appTarget,
    ]

let project = Project(
    name: "Grep",
    // 공유 코어는 패키지 여러 개다(ADR-0017). 제품은 이름으로 찾는다.
    packages: [
        .local(path: "../core/Core"),
        .local(path: "../core/Features/Common"),
        .local(path: "../core/Features/LoggedOut"),
        .local(path: "../core/Features/Terminal"),
        .local(path: "../core/Features/Archive"),
        .local(path: "../core/Features/Settings"),
        .local(path: "../core/Features/LoggedIn"),
        .local(path: "../core/App"),
        .remote(url: "https://github.com/carti1108/carti-RIBs-Swift.git", requirement: .upToNextMinor(from: "0.4.0")),
    ],
    targets: allTargets
)
