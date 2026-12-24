// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Stintbar",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "StintbarCore", targets: ["StintbarCore"]),
        .executable(name: "Stintbar", targets: ["Stintbar"]),
    ],
    targets: [
        .target(name: "StintbarCore"),
        .executableTarget(name: "Stintbar", dependencies: ["StintbarCore"]),
        .testTarget(name: "StintbarCoreTests", dependencies: ["StintbarCore"]),
    ]
)
