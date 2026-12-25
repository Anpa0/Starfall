// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Starfall",
    platforms: [
        .macOS(.v26)
    ],
    targets: [
        .executableTarget(
            name: "Starfall",
            path: "Sources/Starfall"
        )
    ]
)
