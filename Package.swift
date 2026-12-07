// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RedactoConsentSDK",
    defaultLocalization: "en",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "RedactoConsentSDK", targets: ["RedactoConsentSDK"]),
    ],
    targets: [
        .target(
            name: "RedactoConsentSDK",
            resources: [
                .process("PrivacyCenter/Localization/Resources"),
                .process("Resources/redacto-logo.png"),
                // Inter, React's Privacy Center font (SIL OFL 1.1, licence beside it).
                .process("Resources/Fonts"),
                .process("Resources/powered-by-redacto.png"),
            ]
        ),
        .testTarget(name: "RedactoConsentSDKTests", dependencies: ["RedactoConsentSDK"]),
    ]
)
