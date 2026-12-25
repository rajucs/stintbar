// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Wickmeter",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "WickmeterCore", targets: ["WickmeterCore"]),
        .executable(name: "Wickmeter", targets: ["Wickmeter"]),
    ],
    targets: [
        .target(name: "WickmeterCore"),
        .executableTarget(name: "Wickmeter", dependencies: ["WickmeterCore"]),
        .testTarget(name: "WickmeterCoreTests", dependencies: ["WickmeterCore"]),
    ]
)
