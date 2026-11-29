import ProjectDescription

// 그렙 맥 앱(ADR-0021). 생성: `mac/`에서 `tuist generate --no-open`.
//   GrepMacPlatform  OS 어댑터(자리 계산, 설정, 놓기 저장, 단축키, 메뉴 막대, 클립보드)

let deploymentTargets: DeploymentTargets = .macOS("14.0")
let swiftSettings: Settings = .settings(base: ["SWIFT_VERSION": "6.0"])
let bundlePrefix = "com.unwrap.grep.mac"

let platformTarget: Target = .target(
    name: "GrepMacPlatform",
    destinations: .macOS,
    product: .staticFramework,
    bundleId: "\(bundlePrefix).platform",
    deploymentTargets: deploymentTargets,
    sources: ["Platform/Sources/**"],
    settings: swiftSettings
)

let platformTestsTarget: Target = .target(
    name: "GrepMacPlatformTests",
    destinations: .macOS,
    product: .unitTests,
    bundleId: "\(bundlePrefix).platform.tests",
    deploymentTargets: deploymentTargets,
    sources: ["Platform/Tests/**"],
    dependencies: [.target(name: "GrepMacPlatform")],
    settings: swiftSettings
)

let project = Project(
    name: "GrepMac",
    targets: [platformTarget, platformTestsTarget]
)
