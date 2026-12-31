// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Plugs",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "PlugsCore", targets: ["PlugsCore"]),
        .executable(name: "Plugs", targets: ["Plugs"])
    ],
    targets: [
        .target(
            name: "PlugsCore",
            path: "Sources/PlugsCore"
        ),
        .executableTarget(
            name: "Plugs",
            dependencies: ["PlugsCore"],
            path: "Sources/PlugsApp"
        ),
        .testTarget(
            name: "PlugsTests",
            dependencies: ["PlugsCore"],
            path: "Tests/PlugsTests"
        )
    ]
)
