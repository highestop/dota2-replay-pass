// swift-tools-version: 6.0
import PackageDescription

let releaseSettings: [SwiftSetting] = [
    .unsafeFlags(["-Osize"], .when(configuration: .release))
]

let package = Package(
    name: "Dota2ReplayPass",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Dota2ReplayPass", targets: ["Dota2ReplayPass"])
    ],
    targets: [
        .target(
            name: "ReplayPassCore",
            swiftSettings: releaseSettings
        ),
        .executableTarget(
            name: "Dota2ReplayPass",
            dependencies: ["ReplayPassCore"],
            resources: [
                .copy("Resources")
            ],
            swiftSettings: releaseSettings
        ),
        .testTarget(
            name: "ReplayPassCoreTests",
            dependencies: ["ReplayPassCore"]
        )
    ],
    swiftLanguageModes: [.v5]
)
