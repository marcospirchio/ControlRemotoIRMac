// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ControlCore",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ControlCore", targets: ["ControlCore"]),
        .executable(name: "cmc", targets: ["cmc"]),
    ],
    targets: [
        .target(name: "ControlCore"),
        .executableTarget(name: "cmc", dependencies: ["ControlCore"]),
        .testTarget(name: "ControlCoreTests", dependencies: ["ControlCore"]),
    ]
)
