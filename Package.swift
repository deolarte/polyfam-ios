// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PolyFamCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "PolyFamCore",
            targets: ["PolyFamCore"]
        ),
    ],
    targets: [
        .target(
            name: "PolyFamCore",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "PolyFamCoreTests",
            dependencies: ["PolyFamCore"]
        ),
    ]
)
