// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "JuliaCore",
    platforms: [
        .macOS(.v14),
        .visionOS(.v1)
    ],
    products: [
        .library(name: "JuliaCore", targets: ["JuliaCore"]),
        .library(name: "JuliaProcessRuntime", targets: ["JuliaProcessRuntime"])
    ],
    targets: [
        .target(name: "JuliaCore"),
        .target(
            name: "JuliaProcessRuntime",
            dependencies: ["JuliaCore"]
        ),
        .testTarget(
            name: "JuliaCoreTests",
            dependencies: ["JuliaCore", "JuliaProcessRuntime"]
        )
    ],
    swiftLanguageModes: [.v6]
)
