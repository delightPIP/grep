// swift-tools-version: 6.0
import PackageDescription

// 설정 탭 피처(#168). 값·Repository는 core `Account` 영역(AccountDomain·AccountData·AccountTesting)에 있다(ADR-0029).
//   Interface     FeatureSettingsInterface(화면 계약)
//   SettingsMain  FeatureSettings(RIB) · FeatureSettingsTesting(가짜) · 테스트

let ribs: Target.Dependency = .product(name: "RIBs", package: "carti-RIBs-Swift")
func core(_ name: String) -> Target.Dependency { .product(name: name, package: "Core") }
func common(_ name: String) -> Target.Dependency { .product(name: name, package: "Common") }

let package = Package(
    name: "FeatureSettings",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: ["FeatureSettingsInterface", "FeatureSettings", "FeatureSettingsTesting"].map {
        .library(name: $0, targets: [$0])
    },
    dependencies: [
        .package(url: "https://github.com/carti1108/carti-RIBs-Swift.git", .upToNextMinor(from: "0.4.0")),
        .package(path: "../../Core"),
        .package(path: "../Common"),
    ],
    targets: [
        .target(
            name: "FeatureSettingsInterface",
            dependencies: [ribs, core("AccountDomain"), core("ConnectionDomain"), common("PresentationCommon")],
            path: "Interface"
        ),
        .target(
            name: "FeatureSettings",
            dependencies: [ribs, core("AccountDomain"), common("PresentationCommon"), "FeatureSettingsInterface"],
            path: "SettingsMain/Sources"
        ),
        .target(
            name: "FeatureSettingsTesting",
            dependencies: [ribs, "FeatureSettingsInterface"],
            path: "SettingsMain/Testing"
        ),
        .testTarget(
            name: "FeatureSettingsTests",
            dependencies: [
                ribs, core("AccountData"), core("AccountDomain"), core("AccountTesting"), core("AuthTesting"),
                core("ConnectionDomain"), core("NetworkInfrastructure"), core("NetworkTesting"), core("TimeTesting"),
                common("PresentationCommonTesting"), "FeatureSettings", "FeatureSettingsInterface",
                "FeatureSettingsTesting",
            ],
            path: "SettingsMain/Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
