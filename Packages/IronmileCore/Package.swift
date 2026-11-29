// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IronmileCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "IronmileCore", targets: ["IronmileCore"]),
    ],
    targets: [
        .target(name: "IronmileCore"),
        .testTarget(name: "IronmileCoreTests", dependencies: ["IronmileCore"]),
    ]
)
