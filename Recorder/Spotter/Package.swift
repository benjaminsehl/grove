// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Spotter",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "SpotterKit"),
        .executableTarget(name: "spotter", dependencies: ["SpotterKit"]),
        .testTarget(name: "SpotterKitTests", dependencies: ["SpotterKit"]),
    ]
)
