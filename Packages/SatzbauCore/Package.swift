// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SatzbauCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SatzbauCore", targets: ["SatzbauCore"]),
    ],
    targets: [
        .target(name: "SatzbauCore"),
        .testTarget(name: "SatzbauCoreTests", dependencies: ["SatzbauCore"]),
    ]
)
