// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TuneDrop",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "TuneDrop", targets: ["TuneDrop"])
    ],
    targets: [
        .executableTarget(
            name: "TuneDrop",
            path: "Sources/TuneDrop"
        )
    ]
)
