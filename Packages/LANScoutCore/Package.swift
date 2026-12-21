// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LANScoutCore",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(name: "LANScoutCore", targets: ["LANScoutCore"])
    ],
    targets: [
        .target(
            name: "LANScoutCore",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "LANScoutCoreTests",
            dependencies: ["LANScoutCore"]
        )
    ]
)
