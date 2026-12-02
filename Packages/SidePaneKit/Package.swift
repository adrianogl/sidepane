// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SidePaneKit",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "SidePaneKit", targets: ["SidePaneKit"])
    ],
    targets: [
        .target(name: "SidePaneKit"),
        .testTarget(name: "SidePaneKitTests", dependencies: ["SidePaneKit"])
    ]
)
