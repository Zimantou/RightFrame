// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RightFrame",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "RightFrame", targets: ["RightFrame"])
    ],
    targets: [
        .target(name: "RightFrameCore"),
        .executableTarget(
            name: "RightFrame",
            dependencies: ["RightFrameCore"]
        ),
        .testTarget(
            name: "RightFrameCoreTests",
            dependencies: ["RightFrameCore"]
        )
    ]
)
