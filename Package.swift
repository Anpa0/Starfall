// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Starfall",
    platforms: [
        // String form: works under swift-tools-version 5.9 (the .v26 enum needs 6.2).
        .macOS("26.0")
    ],
    targets: [
        .executableTarget(
            name: "Starfall",
            path: "Sources/Starfall"
        )
    ]
)
