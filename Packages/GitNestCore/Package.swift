// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GitNestCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GitNestCore", targets: ["GitNestCore"]),
    ],
    targets: [
        .target(name: "GitNestCore"),
        .testTarget(
            name: "GitNestCoreTests",
            dependencies: ["GitNestCore"]
        ),
    ]
)
