// swift-tools-version: 6.0
import PackageDescription

// 설정 탭 피처(#168). 값·Repository는 core `Account` 영역(AccountDomain·AccountData·AccountTesting)에 있다(ADR-0029).
//   Interface     FeatureSettingsInterface(화면 계약)
//   SettingsMain  FeatureSettings(RIB) · FeatureSettingsTesting(가짜) · 테스트

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }

let package = Package(
    name: "FeatureSettings",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["FeatureSettingsInterface", "FeatureSettings", "FeatureSettingsTesting"].map {
        .library(name: $0, targets: [$0])
    },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../Core"),
    ],
    targets: [
        .target(
            name: "FeatureSettingsInterface",
            dependencies: [ribs, core("GrepCore"), core("AccountDomain")],
            path: "Interface"
        ),
        .target(
            name: "FeatureSettings",
            dependencies: [ribs, core("GrepCore"), core("AccountDomain"), "FeatureSettingsInterface"],
            path: "SettingsMain/Sources"
        ),
        .target(
            name: "FeatureSettingsTesting",
            dependencies: [ribs, core("GrepCore"), core("GrepCoreTesting"), "FeatureSettingsInterface"],
            path: "SettingsMain/Testing"
        ),
        .testTarget(
            name: "FeatureSettingsTests",
            dependencies: [
                ribs, core("GrepCore"), core("GrepCoreTesting"),
                core("AccountDomain"), core("AccountData"), core("AccountTesting"), "FeatureSettingsInterface", "FeatureSettings",
                "FeatureSettingsTesting",
            ],
            path: "SettingsMain/Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
