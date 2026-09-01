// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "EffectiveVoteKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(name: "EffectiveVoteKit", targets: ["EffectiveVoteKit"]),
        .executable(name: "EffectiveVoteDemo", targets: ["EffectiveVoteDemo"])
    ],
    targets: [
        .target(
            name: "EffectiveVoteKit",
            swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]
        ),
        .executableTarget(
            name: "EffectiveVoteDemo",
            dependencies: ["EffectiveVoteKit"],
            swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "EffectiveVoteKitTests",
            dependencies: ["EffectiveVoteKit"]
        )
    ]
)
